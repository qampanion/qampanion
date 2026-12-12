#!/bin/bash
#
# Builds a Qampanion release: archive, sign, notarize, DMG and Sparkle appcast.
# The appcast has one item: this release. It replaces the live appcast.
# It does not publish anything. GitHub Actions (.github/workflows/release.yml) publishes the DMG.
#
# Run it from any folder:
#   Scripts/release.sh                      # full release, needs the settings below
#   RELEASE_DRY_BUILD=1 Scripts/release.sh  # unsigned test build, no secrets
#
# Settings come from environment variables. If the file .env exists in the repository root
# (or the file in RELEASE_ENV_FILE), the script reads it too. A variable that is already set
# in the environment wins over .env. .env.example lists every name. RELEASING.md explains them.
#
# A full release needs:
#   - Xcode, create-dmg, a git checkout of the tag RELEASE_TAG (v<version>) with no changes.
#   - APPLE_TEAM_ID, EXPECTED_CERT_SHA1, SPARKLE_FEED_URL, SPARKLE_PUBLIC_ED_KEY.
#   - A Developer ID Application certificate: DEVELOPER_ID_P12_BASE64 and DEVELOPER_ID_P12_PASSWORD,
#     or (only on a Mac) the certificate in the login keychain.
#   - Notarization: APPLE_ID and APPLE_APP_PASSWORD (an app-specific password) with APPLE_TEAM_ID.
#     Optional other ways: ASC_KEY_ID with ASC_KEY_P8_BASE64 or ASC_KEY_P8_PATH (and ASC_ISSUER_ID
#     for a team key), or (only on a Mac) NOTARY_KEYCHAIN_PROFILE.
#   - The Sparkle private key in SPARKLE_ED_PRIVATE_KEY, or (only on a Mac) in the login keychain.
#   - A section "## [<version>]" in CHANGELOG.md, or an HTML file in RELEASE_NOTES_FILE.
#
# Output (RELEASE_OUTPUT_DIR, default .build/release): Qampanion-<version>.dmg,
# Qampanion-<version>.dmg.sha256, appcast.xml, Qampanion-<version>.html and release-notes.md.

set -euo pipefail
# The script handles secrets. Never trace it.
{ set +x; } 2>/dev/null

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="Qampanion"
SPARKLE_NS="http://www.andymatuschak.org/xml-namespaces/sparkle"

# The names that .env can set. Keep this list and .env.example the same.
ENV_NAMES="RELEASE_TAG APPLE_TEAM_ID EXPECTED_CERT_SHA1 SIGNING_IDENTITY
DEVELOPER_ID_P12_BASE64 DEVELOPER_ID_P12_PASSWORD
APPLE_ID APPLE_APP_PASSWORD NOTARY_KEYCHAIN_PROFILE ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_P8_BASE64 ASC_KEY_P8_PATH
SPARKLE_FEED_URL SPARKLE_PUBLIC_ED_KEY SPARKLE_ED_PRIVATE_KEY SEED_APPCAST
GOOGLE_SERVICE_INFO_PLIST_BASE64 RELEASE_NOTES_FILE RELEASE_NOTES_URL_PREFIX
RELEASE_GITHUB_REPOSITORY RELEASE_OUTPUT_DIR RELEASE_DRY_BUILD CREATE_DMG"

# Child processes must not get these values. The script passes them only where it needs them.
SECRET_NAMES="DEVELOPER_ID_P12_BASE64 DEVELOPER_ID_P12_PASSWORD APPLE_ID APPLE_APP_PASSWORD ASC_KEY_ID ASC_ISSUER_ID
ASC_KEY_P8_BASE64 SPARKLE_ED_PRIVATE_KEY GOOGLE_SERVICE_INFO_PLIST_BASE64"

# State for the cleanup trap.
WORK_DIR=""
KEYCHAIN_PATH=""
ORIGINAL_KEYCHAINS=()
CREATED_PLIST=""
MOUNT_POINT=""
NOTARY_ARGS=()
NOTARY_MODE=""

log() { printf '\n==> %s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

is_ci() { [[ "${GITHUB_ACTIONS:-}" == "true" || "${CI:-}" == "true" ]]; }
is_dry_build() { [[ "${RELEASE_DRY_BUILD:-0}" == "1" ]]; }

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------

is_known_name() {
    local known
    for known in $ENV_NAMES; do
        [[ "$known" == "$1" ]] && return 0
    done
    return 1
}

# Reads NAME=value lines. It does not run the file: no source and no eval.
# Values can be in "..." or '...'. The script does not expand anything in a value.
# A comment must be on its own line. A variable that is already set wins.
load_env_file() {
    local file="$1" line name value number=0
    [[ -f "$file" ]] || fail "settings file not found: $file"
    while IFS= read -r line || [[ -n "$line" ]]; do
        number=$((number + 1))
        line="${line%$'\r'}"
        line="${line#"${line%%[![:space:]]*}"}"
        [[ -z "$line" || "$line" == \#* ]] && continue
        line="${line#export }"
        if [[ ! "$line" =~ ^([A-Z][A-Z0-9_]*)=(.*)$ ]]; then
            fail "$file line $number: use the form NAME=value"
        fi
        name="${BASH_REMATCH[1]}"
        value="${BASH_REMATCH[2]}"
        is_known_name "$name" || fail "$file line $number: unknown name $name"
        value="${value%"${value##*[![:space:]]}"}"
        if [[ "$value" =~ ^\"(.*)\"$ || "$value" =~ ^\'(.*)\'$ ]]; then
            value="${BASH_REMATCH[1]}"
        fi
        [[ -n "${!name+x}" ]] && continue
        printf -v "$name" '%s' "$value"
    done < "$file"
}

load_settings() {
    if [[ -n "${RELEASE_ENV_FILE:-}" ]]; then
        load_env_file "$RELEASE_ENV_FILE"
    elif [[ -f "$REPO_ROOT/.env" ]]; then
        load_env_file "$REPO_ROOT/.env"
    fi
    local name
    for name in $SECRET_NAMES; do
        # shellcheck disable=SC2163 # The name is in the variable.
        export -n "$name" 2> /dev/null || true
    done
    if [[ -z "${RELEASE_TAG:-}" && "${GITHUB_REF_TYPE:-}" == "tag" ]]; then
        RELEASE_TAG="$GITHUB_REF_NAME"
    fi
    RELEASE_GITHUB_REPOSITORY="${RELEASE_GITHUB_REPOSITORY:-${GITHUB_REPOSITORY:-qampanion/Qampanion}}"
    RELEASE_NOTES_URL_PREFIX="${RELEASE_NOTES_URL_PREFIX:-https://qampanion.com/releases/}"
    RELEASE_OUTPUT_DIR="${RELEASE_OUTPUT_DIR:-$REPO_ROOT/.build/release}"
    SIGNING_IDENTITY="${SIGNING_IDENTITY:-Developer ID Application}"
    CREATE_DMG="${CREATE_DMG:-create-dmg}"
}

require() {
    local name
    for name in "$@"; do
        [[ -n "${!name:-}" ]] || fail "$name is not set. See .env.example."
    done
}

# Removes the colons and makes the letters upper case: 5e:e9:... -> 5EE9...
normalize_sha1() {
    printf '%s' "$1" | tr -d ':[:space:]' | tr '[:lower:]' '[:upper:]'
}

check_settings() {
    [[ "$RELEASE_GITHUB_REPOSITORY" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] \
        || fail "RELEASE_GITHUB_REPOSITORY must look like owner/name"
    [[ "$RELEASE_NOTES_URL_PREFIX" == https://*/ ]] || fail "RELEASE_NOTES_URL_PREFIX must start with https:// and end with /"
    if [[ -n "${SPARKLE_FEED_URL:-}" ]]; then
        [[ "$SPARKLE_FEED_URL" == https://* ]] || fail "SPARKLE_FEED_URL must start with https://"
    fi
    if is_dry_build; then
        return
    fi
    require RELEASE_TAG APPLE_TEAM_ID EXPECTED_CERT_SHA1 SPARKLE_FEED_URL SPARKLE_PUBLIC_ED_KEY
    [[ "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || fail "APPLE_TEAM_ID must be 10 letters or digits"
    EXPECTED_CERT_SHA1="$(normalize_sha1 "$EXPECTED_CERT_SHA1")"
    [[ "$EXPECTED_CERT_SHA1" =~ ^[0-9A-F]{40}$ ]] || fail "EXPECTED_CERT_SHA1 must be a SHA-1 fingerprint"
    if is_ci; then
        require DEVELOPER_ID_P12_BASE64 SPARKLE_ED_PRIVATE_KEY
        [[ -n "${APPLE_ID:-}${ASC_KEY_ID:-}" ]] || fail "CI needs APPLE_ID and APPLE_APP_PASSWORD (or an ASC_* API key)"
        [[ -z "${NOTARY_KEYCHAIN_PROFILE:-}" ]] || fail "CI cannot use NOTARY_KEYCHAIN_PROFILE. Use APPLE_ID and APPLE_APP_PASSWORD."
        [[ -z "${SEED_APPCAST:-}" ]] || fail "CI downloads the live appcast. Do not set SEED_APPCAST."
    fi
}

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

cleanup() {
    local status=$?
    set +e
    if [[ -n "$MOUNT_POINT" ]]; then
        hdiutil detach -quiet -force "$MOUNT_POINT" > /dev/null 2>&1
    fi
    if [[ -n "$KEYCHAIN_PATH" ]]; then
        if ((${#ORIGINAL_KEYCHAINS[@]} > 0)); then
            security list-keychains -d user -s "${ORIGINAL_KEYCHAINS[@]}"
        fi
        security delete-keychain "$KEYCHAIN_PATH" > /dev/null 2>&1
    fi
    if [[ -n "$CREATED_PLIST" ]]; then
        rm -f "$CREATED_PLIST"
    fi
    if [[ -n "$WORK_DIR" ]]; then
        rm -rf "$WORK_DIR"
    fi
    exit "$status"
}

# ---------------------------------------------------------------------------
# Version checks
# ---------------------------------------------------------------------------

# The tag must be v<version>. The build number must be a number.
check_tag_and_version() {
    local tag="$1" version="$2" build="$3"
    [[ "$version" =~ ^[0-9][0-9A-Za-z.-]*$ ]] || fail "unexpected version '$version'"
    [[ "$tag" == "v$version" ]] || fail "tag $tag does not match the app version $version (expected v$version)"
    [[ "$build" =~ ^[0-9]+$ ]] || fail "CFBundleVersion '$build' must be a number"
}

xpath() {
    xmllint --nonet --xpath "$2" "$1" 2> /dev/null || true
}

# Checks that the file is an RSS appcast with at least one item.
check_seed_appcast() {
    local file="$1" count
    [[ -s "$file" ]] || fail "the seed appcast is missing or empty: $file"
    xmllint --nonet --noout "$file" 2> /dev/null || fail "the seed appcast is not valid XML: $file"
    [[ "$(xpath "$file" 'name(/*)')" == "rss" ]] || fail "the seed appcast has no <rss> root: $file"
    count="$(xpath "$file" 'count(/rss/channel/item)')"
    [[ "$count" =~ ^[0-9]+$ && "$count" -ge 1 ]] || fail "the seed appcast has no items: $file"
}

# Prints the sparkle:version of every item, one in each line.
appcast_build_numbers() {
    local file="$1" count index value
    count="$(xpath "$file" 'count(/rss/channel/item)')"
    for ((index = 1; index <= count; index++)); do
        value="$(xpath "$file" "string(/rss/channel/item[$index]/*[local-name()='version' and namespace-uri()='$SPARKLE_NS'])")"
        if [[ -z "$value" ]]; then
            value="$(xpath "$file" "string(/rss/channel/item[$index]/enclosure/@*[local-name()='version'])")"
        fi
        [[ "$value" =~ ^[0-9]+$ ]] || fail "appcast item $index has no numeric sparkle:version: '$value'"
        printf '%s\n' "$value"
    done
}

# The new build number must be greater than every build number in the seed appcast.
check_build_is_newer() {
    local build="$1" seed="$2" numbers existing highest=0
    numbers="$(appcast_build_numbers "$seed")"
    for existing in $numbers; do
        if ((10#$existing > highest)); then
            highest=$((10#$existing))
        fi
    done
    ((10#$build > highest)) || fail "build $build must be greater than build $highest in the live appcast"
    printf 'Build %s is newer than build %s in the appcast.\n' "$build" "$highest"
}

# ---------------------------------------------------------------------------
# Release notes
# ---------------------------------------------------------------------------

# Prints the text of "## [<version>]" in CHANGELOG.md, without empty lines at the start and end.
changelog_section() {
    local version="$1" file="$2"
    awk -v heading="## [$version]" '
        /^## / { if (found) exit; if (index($0, heading) == 1) { found = 1; next } }
        found { lines[++n] = $0 }
        END {
            first = 1; while (first <= n && lines[first] ~ /^[[:space:]]*$/) first++
            last = n; while (last >= first && lines[last] ~ /^[[:space:]]*$/) last--
            for (i = first; i <= last; i++) print lines[i]
        }
    ' "$file"
}

# Converts the simple Markdown of a changelog section to a full HTML page.
# The page has a DOCTYPE, so Sparkle links to it and does not embed it in the appcast.
changelog_to_html() {
    local version="$1"
    printf '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n'
    printf '<meta name="color-scheme" content="light dark">\n<title>%s %s</title>\n' "$APP_NAME" "$version"
    printf '<style>body { font: -apple-system-body; font-family: -apple-system, sans-serif; margin: 16px; }</style>\n'
    printf '</head>\n<body>\n<h2>%s %s</h2>\n' "$APP_NAME" "$version"
    awk '
        function esc(s) { gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); return s }
        function close_list() { if (open) { print "</ul>"; open = 0 } }
        /^###[[:space:]]+/ { close_list(); sub(/^###[[:space:]]+/, ""); print "<h3>" esc($0) "</h3>"; next }
        /^[[:space:]]*[-*][[:space:]]+/ {
            if (!open) { print "<ul>"; open = 1 }
            sub(/^[[:space:]]*[-*][[:space:]]+/, ""); print "<li>" esc($0) "</li>"; next
        }
        /^[[:space:]]*$/ { close_list(); next }
        { close_list(); print "<p>" esc($0) "</p>" }
        END { close_list() }
    '
    printf '</body>\n</html>\n'
}

# Writes the Sparkle notes (HTML) and the GitHub Release notes (Markdown).
make_release_notes() {
    local version="$1" html="$2" markdown="$3" section
    section="$(changelog_section "$version" "$REPO_ROOT/CHANGELOG.md")"
    if [[ -n "${RELEASE_NOTES_FILE:-}" ]]; then
        [[ -s "$RELEASE_NOTES_FILE" ]] || fail "RELEASE_NOTES_FILE is empty or missing: $RELEASE_NOTES_FILE"
        grep -qi '<!DOCTYPE' "$RELEASE_NOTES_FILE" || fail "RELEASE_NOTES_FILE must be a full HTML page with <!DOCTYPE html>"
        cp "$RELEASE_NOTES_FILE" "$html"
    else
        [[ "$section" =~ [^[:space:]] ]] \
            || fail "CHANGELOG.md has no text under '## [$version]'. Add it, or set RELEASE_NOTES_FILE."
        printf '%s\n' "$section" | changelog_to_html "$version" > "$html"
    fi
    if [[ "$section" =~ [^[:space:]] ]]; then
        printf '%s\n' "$section" > "$markdown"
    else
        printf '%s %s\n' "$APP_NAME" "$version" > "$markdown"
    fi
}

# ---------------------------------------------------------------------------
# Signing and notarization
# ---------------------------------------------------------------------------

# Imports the .p12 into a new keychain. The cleanup trap deletes it.
import_certificate() {
    local password p12="$WORK_DIR/secrets/certificate.p12" line
    password="$(openssl rand -base64 32)"
    KEYCHAIN_PATH="$WORK_DIR/secrets/release.keychain-db"
    while IFS= read -r line; do
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line#\"}"
        ORIGINAL_KEYCHAINS+=("${line%\"}")
    done < <(security list-keychains -d user)
    security create-keychain -p "$password" "$KEYCHAIN_PATH"
    security set-keychain-settings -lut 21600 "$KEYCHAIN_PATH"
    security unlock-keychain -p "$password" "$KEYCHAIN_PATH"
    printf '%s' "$DEVELOPER_ID_P12_BASE64" | base64 --decode > "$p12" || fail "DEVELOPER_ID_P12_BASE64 is not valid base64"
    security import "$p12" -k "$KEYCHAIN_PATH" -f pkcs12 -P "${DEVELOPER_ID_P12_PASSWORD:-}" \
        -T /usr/bin/codesign -T /usr/bin/security > /dev/null || fail "could not import the .p12 (check the password)"
    rm -f "$p12"
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$KEYCHAIN_PATH" > /dev/null
    security list-keychains -d user -s "$KEYCHAIN_PATH" ${ORIGINAL_KEYCHAINS[@]+"${ORIGINAL_KEYCHAINS[@]}"}
    echo "Imported the certificate into a temporary keychain."
}

# Checks that a valid Developer ID Application identity with the expected fingerprint is available.
check_signing_identity() {
    local line
    line="$(security find-identity -v -p codesigning | grep -F " $EXPECTED_CERT_SHA1 " || true)"
    [[ -n "$line" ]] || fail "no valid signing identity with fingerprint $EXPECTED_CERT_SHA1.
  Check the certificate, its private key and the Apple intermediate certificate (Developer ID G2)."
    [[ "$line" == *"Developer ID Application:"*"($APPLE_TEAM_ID)"* ]] \
        || fail "the identity $EXPECTED_CERT_SHA1 is not a Developer ID Application identity of team $APPLE_TEAM_ID"
    echo "Signing identity found: $EXPECTED_CERT_SHA1"
}

# Chooses the notarization credentials. Order: Apple ID, App Store Connect API key, keychain profile.
# A mode with only some of its values fails. The script never prints the password.
prepare_notary_auth() {
    local key_file has_apple_id=0 has_api_key=0
    if [[ -n "${APPLE_ID:-}" || -n "${APPLE_APP_PASSWORD:-}" ]]; then
        [[ -n "${APPLE_ID:-}" ]] || fail "APPLE_APP_PASSWORD is set. Set APPLE_ID too."
        [[ -n "${APPLE_APP_PASSWORD:-}" ]] || fail "APPLE_ID is set. Set APPLE_APP_PASSWORD too."
        [[ -n "${APPLE_TEAM_ID:-}" ]] || fail "APPLE_ID is set. Set APPLE_TEAM_ID too."
        has_apple_id=1
    fi
    if [[ -n "${ASC_KEY_ID:-}${ASC_ISSUER_ID:-}${ASC_KEY_P8_BASE64:-}${ASC_KEY_P8_PATH:-}" ]]; then
        [[ -n "${ASC_KEY_ID:-}" ]] || fail "an ASC_* value is set. Set ASC_KEY_ID too."
        [[ -n "${ASC_KEY_P8_BASE64:-}${ASC_KEY_P8_PATH:-}" ]] \
            || fail "ASC_KEY_ID is set. Set ASC_KEY_P8_BASE64 or ASC_KEY_P8_PATH too."
        has_api_key=1
    fi
    if [[ "$has_apple_id" == "1" ]]; then
        # notarytool has no documented way to read the password from a file or a variable.
        # The value goes only to notarytool and is never printed.
        NOTARY_MODE="apple-id"
        NOTARY_ARGS=(--apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" --password "$APPLE_APP_PASSWORD")
    elif [[ "$has_api_key" == "1" ]]; then
        NOTARY_MODE="api-key"
        if [[ -n "${ASC_KEY_P8_BASE64:-}" ]]; then
            key_file="$WORK_DIR/secrets/AuthKey.p8"
            printf '%s' "$ASC_KEY_P8_BASE64" | base64 --decode > "$key_file" || fail "ASC_KEY_P8_BASE64 is not valid base64"
        elif [[ -n "${ASC_KEY_P8_PATH:-}" ]]; then
            key_file="$ASC_KEY_P8_PATH"
            [[ -f "$key_file" ]] || fail "ASC_KEY_P8_PATH does not point to a file"
        fi
        NOTARY_ARGS=(--key "$key_file" --key-id "$ASC_KEY_ID")
        # An individual API key has no issuer ID.
        if [[ -n "${ASC_ISSUER_ID:-}" ]]; then
            NOTARY_ARGS+=(--issuer "$ASC_ISSUER_ID")
        fi
    elif [[ -n "${NOTARY_KEYCHAIN_PROFILE:-}" ]]; then
        NOTARY_MODE="keychain-profile"
        NOTARY_ARGS=(--keychain-profile "$NOTARY_KEYCHAIN_PROFILE")
    else
        fail "no notarization credentials. Set APPLE_ID and APPLE_APP_PASSWORD (or an ASC_* API key, or NOTARY_KEYCHAIN_PROFILE)."
    fi
    echo "Notarization uses: $NOTARY_MODE"
}

# Sends a file to the Apple notary service, waits, and fails if Apple does not accept it.
notarize() {
    local file="$1" result status id
    result="$WORK_DIR/notary-$(basename "$file").json"
    xcrun notarytool submit "$file" "${NOTARY_ARGS[@]}" --wait --timeout 1h --output-format json > "$result" || true
    status="$(plutil -extract status raw -o - "$result" 2> /dev/null || true)"
    id="$(plutil -extract id raw -o - "$result" 2> /dev/null || true)"
    echo "Notarization of $(basename "$file"): ${status:-no result} (${id:-no id})"
    if [[ "$status" != "Accepted" ]]; then
        if [[ -n "$id" ]]; then
            xcrun notarytool log "$id" "${NOTARY_ARGS[@]}" || true
        fi
        fail "Apple did not accept $(basename "$file")"
    fi
}

# Checks the signature, the team, the hardened runtime and the certificate fingerprint.
verify_app_signature() {
    local app="$1" details team actual
    codesign --verify --deep --strict "$app"
    details="$(codesign -dv --verbose=4 "$app" 2>&1)"
    team="$(printf '%s\n' "$details" | sed -n 's/^TeamIdentifier=//p')"
    [[ "$team" == "$APPLE_TEAM_ID" ]] || fail "the app is signed by team '$team', not $APPLE_TEAM_ID"
    printf '%s\n' "$details" | grep -q '^CodeDirectory.*flags=.*runtime' || fail "the app has no hardened runtime"
    mkdir -p "$WORK_DIR/certs"
    codesign -d --extract-certificates="$WORK_DIR/certs/cert" "$app" 2> /dev/null
    actual="$(openssl x509 -inform DER -in "$WORK_DIR/certs/cert0" -noout -fingerprint -sha1 | cut -d= -f2)"
    actual="$(normalize_sha1 "$actual")"
    [[ "$actual" == "$EXPECTED_CERT_SHA1" ]] || fail "unexpected signing certificate.
  expected: $EXPECTED_CERT_SHA1
  actual:   $actual
  If you changed the certificate on purpose, update EXPECTED_CERT_SHA1."
    echo "Signature, team and certificate are correct."
}

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

check_git_state() {
    git -C "$REPO_ROOT" rev-parse --git-dir > /dev/null 2>&1 || fail "run the script in a git checkout"
    [[ -z "$(git -C "$REPO_ROOT" status --porcelain -- .)" ]] || fail "the repository has changes. Commit or stash them."
    local head tag
    head="$(git -C "$REPO_ROOT" rev-parse HEAD)"
    tag="$(git -C "$REPO_ROOT" rev-parse -q --verify "refs/tags/$RELEASE_TAG^{commit}" || true)"
    [[ -n "$tag" ]] || fail "the tag $RELEASE_TAG does not exist in this checkout"
    [[ "$head" == "$tag" ]] || fail "HEAD is not the tag $RELEASE_TAG. Run: git checkout $RELEASE_TAG"
}

# Sets ANALYTICS_ENABLED. Writes GoogleService-Info.plist from the secret if it is set.
prepare_analytics() {
    local plist="$REPO_ROOT/Qampanion/Resources/GoogleService-Info.plist"
    if is_dry_build; then
        ANALYTICS_ENABLED="NO"
    elif [[ -n "${GOOGLE_SERVICE_INFO_PLIST_BASE64:-}" ]]; then
        [[ ! -e "$plist" ]] || fail "GoogleService-Info.plist already exists. Move it away, or unset GOOGLE_SERVICE_INFO_PLIST_BASE64."
        CREATED_PLIST="$plist"
        (umask 077 && printf '%s' "$GOOGLE_SERVICE_INFO_PLIST_BASE64" | base64 --decode > "$plist") \
            || fail "GOOGLE_SERVICE_INFO_PLIST_BASE64 is not valid base64"
        plutil -lint -s "$plist" || fail "GOOGLE_SERVICE_INFO_PLIST_BASE64 is not a valid plist"
        ANALYTICS_ENABLED="YES"
    elif [[ -f "$plist" ]]; then
        # Only on a Mac: the ignored local file is used as it is. The script does not delete it.
        warn "uses the local GoogleService-Info.plist. Analytics is on."
        ANALYTICS_ENABLED="YES"
    else
        warn "GOOGLE_SERVICE_INFO_PLIST_BASE64 is not set. This build has no analytics (ANALYTICS_ENABLED=NO)."
        ANALYTICS_ENABLED="NO"
    fi
}

archive_app() {
    local archive="$1" settings
    settings=(
        "ANALYTICS_ENABLED=$ANALYTICS_ENABLED"
        "SPARKLE_FEED_URL=${SPARKLE_FEED_URL:-}"
        "SPARKLE_PUBLIC_ED_KEY=${SPARKLE_PUBLIC_ED_KEY:-}"
    )
    if is_dry_build; then
        settings+=("CODE_SIGNING_ALLOWED=NO")
    else
        settings+=(
            "DEVELOPMENT_TEAM=$APPLE_TEAM_ID"
            "CODE_SIGN_STYLE=Manual"
            "CODE_SIGN_IDENTITY=$SIGNING_IDENTITY"
        )
    fi
    xcodebuild archive \
        -workspace "$REPO_ROOT/Qampanion.xcworkspace" \
        -scheme "$APP_NAME" \
        -configuration Release \
        -destination "generic/platform=macOS" \
        -archivePath "$archive" \
        -derivedDataPath "$WORK_DIR/DerivedData" \
        -disableAutomaticPackageResolution \
        -skipMacroValidation \
        -skipPackagePluginValidation \
        -quiet \
        "${settings[@]}"
    [[ -d "$archive/Products/Applications/$APP_NAME.app" ]] || fail "the archive has no $APP_NAME.app"
}

export_app() {
    local archive="$1" export_dir="$2" options="$WORK_DIR/ExportOptions.plist"
    plutil -create xml1 "$options"
    plutil -insert method -string developer-id "$options"
    plutil -insert teamID -string "$APPLE_TEAM_ID" "$options"
    plutil -insert signingStyle -string manual "$options"
    plutil -insert signingCertificate -string "$SIGNING_IDENTITY" "$options"
    xcodebuild -exportArchive -archivePath "$archive" -exportPath "$export_dir" -exportOptionsPlist "$options" -quiet
    [[ -d "$export_dir/$APP_NAME.app" ]] || fail "the export has no $APP_NAME.app"
}

plist_value() {
    /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2> /dev/null || true
}

# Checks the values that the build writes into Info.plist and the command-line tools in the app.
check_app_contents() {
    local app="$1" binary
    if [[ -n "${SPARKLE_FEED_URL:-}" ]]; then
        [[ "$(plist_value "$app" SUFeedURL)" == "$SPARKLE_FEED_URL" ]] || fail "SUFeedURL in the app is not $SPARKLE_FEED_URL"
    fi
    if [[ -n "${SPARKLE_PUBLIC_ED_KEY:-}" ]]; then
        [[ "$(plist_value "$app" SUPublicEDKey)" == "$SPARKLE_PUBLIC_ED_KEY" ]] || fail "SUPublicEDKey in the app is not SPARKLE_PUBLIC_ED_KEY"
    fi
    [[ "$(plist_value "$app" QampanionAnalyticsEnabled)" == "$ANALYTICS_ENABLED" ]] \
        || fail "QampanionAnalyticsEnabled in the app is not $ANALYTICS_ENABLED"
    for binary in QampanionCLI QampanionMCP; do
        [[ -x "$app/Contents/MacOS/$binary" ]] || fail "the app has no Contents/MacOS/$binary"
    done
}

# ---------------------------------------------------------------------------
# DMG
# ---------------------------------------------------------------------------

run_create_dmg() {
    local app="$1" dmg="$2" background="$3" source_dir="$4"
    shift 4
    "$CREATE_DMG" \
        --volname "$APP_NAME" \
        --volicon "$app/Contents/Resources/AppIcon.icns" \
        --background "$background" \
        --window-pos 200 120 \
        --window-size 660 380 \
        --icon-size 80 \
        --icon "$APP_NAME.app" 160 197 \
        --hide-extension "$APP_NAME.app" \
        --app-drop-link 490 197 \
        "$@" \
        "$dmg" \
        "$source_dir"
}

# Makes the styled DMG. It never falls back to a DMG without the Finder layout.
make_dmg() {
    local app="$1" dmg="$2" dmg_dir="$WORK_DIR/dmg"
    command -v "$CREATE_DMG" > /dev/null || fail "create-dmg not found. Install it or set CREATE_DMG."
    [[ -f "$app/Contents/Resources/AppIcon.icns" ]] || fail "the app has no AppIcon.icns"
    mkdir -p "$dmg_dir/source"
    ditto "$app" "$dmg_dir/source/$APP_NAME.app"
    tiffutil -cathidpicheck "$SCRIPT_DIR/dmg/dmg-background.png" "$SCRIPT_DIR/dmg/dmg-background@2x.png" \
        -out "$dmg_dir/background.tiff"
    if ! run_create_dmg "$app" "$dmg" "$dmg_dir/background.tiff" "$dmg_dir/source"; then
        warn "create-dmg failed. It tries again with a longer wait for Finder."
        rm -f "$dmg"
        run_create_dmg "$app" "$dmg" "$dmg_dir/background.tiff" "$dmg_dir/source" --applescript-sleep-duration 15 \
            || fail "create-dmg failed two times. Read RELEASING.md before you change the DMG step."
    fi
    [[ -f "$dmg" ]] || fail "create-dmg made no DMG"
}

# Mounts the DMG and checks its contents. In a full release it checks the copied app too.
check_dmg() {
    local dmg="$1"
    hdiutil verify -quiet "$dmg"
    MOUNT_POINT="$WORK_DIR/mount"
    mkdir -p "$MOUNT_POINT"
    hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$MOUNT_POINT" "$dmg"
    [[ -d "$MOUNT_POINT/$APP_NAME.app" ]] || fail "the DMG has no $APP_NAME.app"
    [[ "$(readlink "$MOUNT_POINT/Applications")" == "/Applications" ]] || fail "the DMG has no Applications link"
    [[ -f "$MOUNT_POINT/.DS_Store" ]] || fail "the DMG has no Finder layout (.DS_Store)"
    [[ -d "$MOUNT_POINT/.background" ]] || fail "the DMG has no background image"
    if ! is_dry_build; then
        verify_app_signature "$MOUNT_POINT/$APP_NAME.app"
        spctl -a -t exec -vv "$MOUNT_POINT/$APP_NAME.app"
    fi
    hdiutil detach -quiet "$MOUNT_POINT"
    MOUNT_POINT=""
    echo "DMG contents are correct."
}

# ---------------------------------------------------------------------------
# Appcast
# ---------------------------------------------------------------------------

# Gets the live appcast, or SEED_APPCAST on a Mac. Fails if it is missing or not valid.
# The script uses it only to check the build number. The new appcast does not keep its items.
get_seed_appcast() {
    local seed="$1"
    if [[ -n "${SEED_APPCAST:-}" ]]; then
        [[ -f "$SEED_APPCAST" ]] || fail "SEED_APPCAST does not point to a file"
        cp "$SEED_APPCAST" "$seed"
        echo "Seed appcast: $SEED_APPCAST"
    else
        curl -fsSL --proto '=https' --retry 3 --max-time 60 -o "$seed" "$SPARKLE_FEED_URL" \
            || fail "could not download $SPARKLE_FEED_URL"
        echo "Seed appcast: $SPARKLE_FEED_URL"
    fi
    check_seed_appcast "$seed"
}

# Runs a Sparkle tool with the private key on standard input, or (only on a Mac) with the login keychain.
run_with_sparkle_key() {
    local tool="$1"
    shift
    if [[ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]]; then
        printf '%s' "$SPARKLE_ED_PRIVATE_KEY" | "$tool" --ed-key-file - "$@"
    else
        "$tool" "$@"
    fi
}

# Checks the appcast: one item, for this build, with a valid signature of the DMG.
check_generated_appcast() {
    local appcast="$1" version="$2" build="$3" dmg="$4" download_prefix="$5" notes_name="$6" sign_update="$7"
    local count item prefix signature
    xmllint --nonet --noout "$appcast" || fail "the generated appcast is not valid XML"
    count="$(xpath "$appcast" 'count(/rss/channel/item)')"
    [[ "$count" == "1" ]] || fail "the appcast has $count items, expected 1"
    item="/rss/channel/item[1]"
    prefix="$item/*[namespace-uri()='$SPARKLE_NS']"
    [[ "$(xpath "$appcast" "string(${prefix}[local-name()='version'])")" == "$build" ]] \
        || fail "the item does not have the build $build"
    [[ "$(xpath "$appcast" "string(${prefix}[local-name()='shortVersionString'])")" == "$version" ]] \
        || fail "the item does not have the version $version"
    [[ "$(xpath "$appcast" "string($item/enclosure/@url)")" == "$download_prefix$(basename "$dmg")" ]] \
        || fail "the item does not point to $download_prefix$(basename "$dmg")"
    [[ "$(xpath "$appcast" "string($item/enclosure/@length)")" == "$(stat -f %z "$dmg")" ]] \
        || fail "the item has a wrong length"
    [[ "$(xpath "$appcast" "string(${prefix}[local-name()='releaseNotesLink'])")" == "$RELEASE_NOTES_URL_PREFIX$notes_name" ]] \
        || fail "the item does not link to $RELEASE_NOTES_URL_PREFIX$notes_name"
    signature="$(xpath "$appcast" "string($item/enclosure/@*[local-name()='edSignature'])")"
    [[ -n "$signature" ]] || fail "the item has no EdDSA signature"
    run_with_sparkle_key "$sign_update" --verify "$dmg" "$signature" > /dev/null \
        || fail "the EdDSA signature in the appcast is not valid for the DMG"
    echo "Appcast has one item: build $build, signature verified."
}

# Makes a new appcast with only this release. The live appcast is replaced, not extended.
generate_appcast() {
    local dmg="$1" notes="$2" output="$3" version="$4" build="$5"
    local bin="$WORK_DIR/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin"
    local dir="$WORK_DIR/sparkle" download_prefix
    [[ -x "$bin/generate_appcast" && -x "$bin/sign_update" ]] || fail "Sparkle tools not found in $bin"
    download_prefix="https://github.com/$RELEASE_GITHUB_REPOSITORY/releases/download/v$version/"
    rm -rf "$dir"
    mkdir -p "$dir"
    cp "$dmg" "$dir/"
    # Sparkle uses the notes file that has the same name as the archive.
    cp "$notes" "$dir/$(basename "$dmg" .dmg).html"
    run_with_sparkle_key "$bin/generate_appcast" \
        --download-url-prefix "$download_prefix" \
        --release-notes-url-prefix "$RELEASE_NOTES_URL_PREFIX" \
        --maximum-deltas 0 \
        "$dir" 2>&1 | tee "$WORK_DIR/generate_appcast.log"
    # generate_appcast only warns about a wrong key. Installed apps would reject this update.
    if grep -qi 'does not match' "$WORK_DIR/generate_appcast.log"; then
        fail "the Sparkle private key does not match SUPublicEDKey in the app"
    fi
    check_generated_appcast "$dir/appcast.xml" "$version" "$build" "$dmg" "$download_prefix" \
        "$(basename "$notes")" "$bin/sign_update"
    cp "$dir/appcast.xml" "$output"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
    load_settings
    check_settings
    xcodebuild -version

    WORK_DIR="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/qampanion-release.XXXXXX")"
    trap cleanup EXIT
    trap 'exit 130' INT TERM
    (umask 077 && mkdir "$WORK_DIR/secrets")

    local out="$RELEASE_OUTPUT_DIR"
    mkdir -p "$out"
    rm -f "$out"/Qampanion-*.dmg "$out"/Qampanion-*.dmg.sha256 "$out"/Qampanion-*.html "$out/appcast.xml" \
        "$out/release-notes.md" "$out/DRY-BUILD-DO-NOT-PUBLISH.txt"

    if is_dry_build; then
        warn "dry build: no signing, no notarization, no analytics. Do not publish the output."
    else
        check_git_state
        if [[ -n "${DEVELOPER_ID_P12_BASE64:-}" ]]; then
            import_certificate
        fi
        check_signing_identity
        prepare_notary_auth
    fi
    prepare_analytics

    local seed=""
    if [[ -n "${SEED_APPCAST:-}" || -n "${SPARKLE_FEED_URL:-}" ]]; then
        log "Getting the seed appcast..."
        seed="$WORK_DIR/seed-appcast.xml"
        get_seed_appcast "$seed"
    else
        warn "dry build without SPARKLE_FEED_URL or SEED_APPCAST: no appcast checks."
    fi

    log "Archiving $APP_NAME (Release)..."
    local archive="$WORK_DIR/$APP_NAME.xcarchive" app
    archive_app "$archive"
    if is_dry_build; then
        app="$archive/Products/Applications/$APP_NAME.app"
    else
        log "Exporting the app..."
        export_app "$archive" "$WORK_DIR/export"
        app="$WORK_DIR/export/$APP_NAME.app"
        verify_app_signature "$app"
    fi

    log "Checking the version..."
    local version build
    version="$(plist_value "$app" CFBundleShortVersionString)"
    build="$(plist_value "$app" CFBundleVersion)"
    echo "Version $version, build $build"
    check_tag_and_version "${RELEASE_TAG:-v$version}" "$version" "$build"
    if [[ -n "$seed" ]]; then
        check_build_is_newer "$build" "$seed"
    fi
    check_app_contents "$app"

    local dmg="$out/$APP_NAME-$version.dmg" notes="$out/$APP_NAME-$version.html"
    log "Writing the release notes..."
    make_release_notes "$version" "$notes" "$out/release-notes.md"

    if ! is_dry_build; then
        log "Notarizing the app..."
        local app_zip="$WORK_DIR/$APP_NAME-$version-app.zip"
        ditto -c -k --sequesterRsrc --keepParent "$app" "$app_zip"
        notarize "$app_zip"
        xcrun stapler staple "$app"
        xcrun stapler validate "$app"
        spctl -a -t exec -vv "$app"
    fi

    log "Creating the DMG..."
    make_dmg "$app" "$dmg"
    if ! is_dry_build; then
        local keychain_args=()
        if [[ -n "$KEYCHAIN_PATH" ]]; then
            keychain_args=(--keychain "$KEYCHAIN_PATH")
        fi
        codesign --sign "$EXPECTED_CERT_SHA1" ${keychain_args[@]+"${keychain_args[@]}"} --timestamp "$dmg"
        codesign --verify --strict "$dmg"
        log "Notarizing the DMG..."
        notarize "$dmg"
        xcrun stapler staple "$dmg"
        xcrun stapler validate "$dmg"
        spctl -a -t open --context context:primary-signature -vv "$dmg"
    fi
    check_dmg "$dmg"

    local can_sign_appcast=1
    if is_dry_build && [[ -z "${SPARKLE_ED_PRIVATE_KEY:-}" ]]; then
        can_sign_appcast=0
    fi
    if [[ "$can_sign_appcast" == "1" ]]; then
        log "Generating the appcast..."
        generate_appcast "$dmg" "$notes" "$out/appcast.xml" "$version" "$build"
    else
        warn "dry build without SPARKLE_ED_PRIVATE_KEY: no appcast."
    fi

    (cd "$out" && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")

    if is_dry_build; then
        echo "This output is a dry build. Do not publish it." > "$out/DRY-BUILD-DO-NOT-PUBLISH.txt"
    fi

    log "Release $version (build $build) is ready in $out"
    (cd "$out" && ls -1)
    echo "SHA-256: $(cat "$dmg.sha256")"
}

# Tests can source this file and call the functions without running main.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
