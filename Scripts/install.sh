#!/bin/sh
# Install Qampanion for AI agents.
# Usage: curl -fsSL https://raw.githubusercontent.com/qampanion/qampanion/main/Scripts/install.sh | sh -s -- --platform ios|android|macos|all
set -eu

APPCAST_URL="https://github.com/qampanion/qampanion/releases/latest/download/appcast.xml"
DMG_URL_PREFIX="https://github.com/qampanion/qampanion/releases/"
LATEST_DMG_URL="${DMG_URL_PREFIX}latest/download/Qampanion.dmg"
TEAM_ID="AWB8DKZQ82"
APP_PATH="/Applications/Qampanion.app"
BIN_DIR="$HOME/.local/bin"

step="validating arguments"
tmp_dir=""
mount_dir=""

cleanup() {
    status=$?
    if [ "$status" -ne 0 ]; then
        echo
        echo "Qampanion installation failed at step: $step."
        echo "Show this output to the user. To try again, run the same command."
    fi
    if [ -n "$mount_dir" ]; then
        hdiutil detach -quiet "$mount_dir" 2>/dev/null || true
    fi
    if [ -n "$tmp_dir" ]; then
        rm -rf "$tmp_dir"
    fi
}
trap cleanup EXIT

usage() {
    echo "Usage: curl -fsSL https://raw.githubusercontent.com/qampanion/qampanion/main/Scripts/install.sh | sh -s -- --platform ios|android|macos|all" >&2
}

platform=""
while [ $# -gt 0 ]; do
    case "$1" in
        --platform)
            if [ $# -lt 2 ]; then
                echo "Error: --platform needs a value (ios, android, macos, or all)." >&2
                usage
                exit 1
            fi
            platform="$2"
            shift 2
            ;;
        --platform=*)
            platform="${1#--platform=}"
            shift
            ;;
        *)
            echo "Error: unknown argument '$1'." >&2
            usage
            exit 1
            ;;
    esac
done

case "$platform" in
    ios)
        platforms_label="ios"
        ;;
    android)
        platforms_label="android"
        ;;
    macos)
        platforms_label="macos"
        ;;
    all)
        platforms_label="ios, android"
        ;;
    *)
        echo "Error: --platform is required and must be ios, android, macos, or all." >&2
        usage
        exit 1
        ;;
esac

step="downloading Qampanion"
echo "==> Downloading Qampanion"
dmg_url=$(curl -fsSL --proto '=https' --tlsv1.2 --max-time 30 "$APPCAST_URL" 2>/dev/null | grep -o 'enclosure url="[^"]*"' | head -1 | cut -d'"' -f2 || true)
if [ -z "$dmg_url" ]; then
    echo "Could not read the download link from $APPCAST_URL. Using the latest GitHub release."
    dmg_url="$LATEST_DMG_URL"
fi
case "$dmg_url" in
    "$DMG_URL_PREFIX"*) ;;
    *)
        echo "Error: the download link is not a Qampanion GitHub release: $dmg_url" >&2
        exit 1
        ;;
esac

tmp_dir=$(mktemp -d)
dmg_file="$tmp_dir/Qampanion.dmg"
curl -fSL --proto '=https' --tlsv1.2 -o "$dmg_file" "$dmg_url"

step="mounting the disk image"
echo "==> Installing Qampanion.app"
mount_dir="$tmp_dir/mount"
mkdir -p "$mount_dir"
hdiutil attach -nobrowse -quiet -readonly -mountpoint "$mount_dir" "$dmg_file"
new_app="$tmp_dir/Qampanion.app"
ditto "$mount_dir/Qampanion.app" "$new_app"
hdiutil detach -quiet "$mount_dir"
mount_dir=""

step="checking the signature of Qampanion.app"
echo "==> Checking the signature"
codesign --verify --deep --strict "$new_app"
found_team=$(codesign -dv "$new_app" 2>&1 | sed -n 's/^TeamIdentifier=//p')
if [ "$found_team" != "$TEAM_ID" ]; then
    echo "Error: the app is signed by team '$found_team'. Expected '$TEAM_ID'. Nothing is installed." >&2
    exit 1
fi
spctl --assess --type execute "$new_app"

step="installing Qampanion.app"
if pgrep -x Qampanion >/dev/null 2>&1; then
    echo "Qampanion was running. It is now closed."
    pkill -x Qampanion || true
    sleep 2
fi
rm -rf "$APP_PATH"
ditto "$new_app" "$APP_PATH"

step="adding commands to $BIN_DIR"
echo "==> Adding commands to $BIN_DIR"
mkdir -p "$BIN_DIR"
ln -sf "$APP_PATH/Contents/MacOS/QampanionCLI" "$BIN_DIR/qampanion"
ln -sf "$APP_PATH/Contents/MacOS/QampanionMCP" "$BIN_DIR/qampanion-mcp"

zshrc="$HOME/.zshrc"
if ! grep -qs '.local/bin' "$zshrc" 2>/dev/null; then
    # shellcheck disable=SC2016
    echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$zshrc"
    echo "Added ~/.local/bin to PATH in ~/.zshrc"
fi

step="installing the skill for AI agents"
echo "==> Installing the skill for AI agents"
"$BIN_DIR/qampanion" install-skill

step="installing dependencies"
echo "==> Installing dependencies"
if [ "$platform" = "ios" ] || [ "$platform" = "all" ]; then
    "$BIN_DIR/qampanion" install-dependencies --platform apple
    "$BIN_DIR/qampanion" install-runtime --os ios
fi
if [ "$platform" = "android" ] || [ "$platform" = "all" ]; then
    "$BIN_DIR/qampanion" install-dependencies --platform android
    "$BIN_DIR/qampanion" install-runtime --os android
fi
if [ "$platform" = "macos" ] || [ "$platform" = "all" ]; then
    # Shows the macOS permission prompts. macOS has no runtime to install.
    "$BIN_DIR/qampanion" install-dependencies --platform macos
fi

echo
echo "Qampanion and dependencies are installed successfully."
echo
echo "Next steps for the AI agent:"
echo "1. Add the MCP server (stdio): /Applications/Qampanion.app/Contents/MacOS/QampanionMCP"
echo "   If the MCP tools are not available after that, ask the user to restart the agent session."
echo "2. Load the Qampanion skill."
echo "3. Call check_dependencies. Make sure the selected platforms are healthy."
if [ "$platform" = "macos" ] || [ "$platform" = "all" ]; then
    echo "   If a macOS permission is missing, ask the user to allow it in System Settings > Privacy & Security."
    echo "   After the user allows Screen Recording, ask the user to restart the app that ran this script."
fi
case "$platform" in
    macos)
        echo "4. Use the device This Mac (ID this-mac). Do not create a device."
        ;;
    all)
        echo "4. Create a device for each of these platforms: $platforms_label."
        echo "   For macOS, use the device This Mac (ID this-mac). Do not create a macOS device."
        ;;
    *)
        echo "4. Create a device for each selected platform: $platforms_label."
        ;;
esac
echo "5. Tell the user which devices are ready."
