# Releasing Qampanion

`Scripts/release.sh` builds, signs and notarizes the app. It makes the DMG, its SHA-256, `appcast.xml` and the release notes. It publishes nothing.
`.github/workflows/release.yml` runs the script for a `v*` tag and publishes the DMG in a GitHub Release.
You upload the appcast and the notes to the website.

`appcast.xml` has one item: the new release. It replaces the live file. The script reads the live appcast only to check that the new build number is greater.

## One-time setup

Run these commands on your Mac in the repository root. They send each value straight to GitHub. Never paste a key into a chat, an issue or a log.

1. In **Settings → Environments**, create `release`. Add yourself as a required reviewer.
   For `release`, allow only the tags `v*`. Add a tag ruleset so that only you can create, move or delete `v*` tags.
2. Developer ID certificate. In Keychain Access, open **My Certificates**. Export "Developer ID Application: …" with its private key as a `.p12` file with a strong password.

   ```bash
   base64 -i DeveloperID.p12 | gh secret set DEVELOPER_ID_P12_BASE64 --env release
   gh secret set DEVELOPER_ID_P12_PASSWORD --env release   # asks for the password
   security find-identity -v -p codesigning                # the 40-character value is the SHA-1
   gh variable set EXPECTED_CERT_SHA1 --env release --body "<SHA-1>"
   gh variable set APPLE_TEAM_ID --env release --body "<Team ID>"
   rm DeveloperID.p12
   ```

3. Notarization. Sign in at https://account.apple.com. Open **Sign-In and Security → App-Specific Passwords** and create one, for example "Qampanion notarization". Two-factor authentication must be on. Apple shows the password only once.

   ```bash
   gh secret set APPLE_ID --env release             # asks for your Apple ID e-mail
   gh secret set APPLE_APP_PASSWORD --env release   # asks for the app-specific password
   ```

   Optional other way: an App Store Connect API key (`ASC_KEY_ID`, `ASC_KEY_P8_BASE64`, and `ASC_ISSUER_ID` for a team key). The script uses it only when `APPLE_ID` is not set.

4. Sparkle key. Use the **same** EdDSA key as before. The old key is in your login keychain or in your private Sparkle backup folder. `generate_keys` is in `DerivedData/…/SourcePackages/artifacts/sparkle/Sparkle/bin/` after a build.

   ```bash
   ./generate_keys -p                     # prints the public key
   gh variable set SPARKLE_PUBLIC_ED_KEY --env release --body "<public key>"
   gh variable set SPARKLE_FEED_URL --env release --body "https://qampanion.com/releases/appcast.xml"
   ./generate_keys -x sparkle-private.txt
   gh secret set SPARKLE_ED_PRIVATE_KEY --env release < sparkle-private.txt
   rm sparkle-private.txt
   ```

5. Analytics (optional). Without this secret the release has no analytics.

   ```bash
   base64 -i Qampanion/Resources/GoogleService-Info.plist | gh secret set GOOGLE_SERVICE_INFO_PLIST_BASE64 --env release
   ```

| Name | Type | Environment |
|---|---|---|
| `APPLE_TEAM_ID`, `EXPECTED_CERT_SHA1`, `SPARKLE_FEED_URL`, `SPARKLE_PUBLIC_ED_KEY` | variable | release |
| `SIGNING_IDENTITY` (optional, default `Developer ID Application`) | variable | release |
| `DEVELOPER_ID_P12_BASE64`, `DEVELOPER_ID_P12_PASSWORD`, `APPLE_ID`, `APPLE_APP_PASSWORD`, `SPARKLE_ED_PRIVATE_KEY` | secret | release |
| `GOOGLE_SERVICE_INFO_PLIST_BASE64`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8_BASE64` (all optional) | secret | release |

`.env.example` lists every name.

## Cut a release

1. Set the new `MARKETING_VERSION` and a higher `CURRENT_PROJECT_VERSION` in **all** targets. The build number must be greater than every build in the live appcast.
2. In `CHANGELOG.md`, rename `[Unreleased]` to `## [<version>] - <date>` and add a new empty `[Unreleased]`. The release notes come from this section.
3. Merge to `main`. Then tag the merge commit and push the tag:

   ```bash
   git tag v<version> && git push origin v<version>
   ```

4. In **Actions → Release**, approve the `release` environment. The job checks the tag, builds, signs, notarizes and publishes the GitHub Release.
5. Download the artifact `release-v<version>`. Upload `Qampanion-<version>.html` to `https://qampanion.com/releases/`. Then replace the live `appcast.xml` with the new one.
6. Check the live appcast. Check that an installed older version finds the update.
7. Update the cask in `qampanion/homebrew-tap` by hand (version and SHA-256 from the release output).

The workflow stops if a GitHub Release for the tag already exists. It never replaces a DMG.

The GitHub Release has two copies of the DMG: `Qampanion-<version>.dmg` (the appcast uses it) and `Qampanion.dmg`. The website download button and `Scripts/install.sh` use `https://github.com/qampanion/qampanion/releases/latest/download/Qampanion.dmg`. Only `appcast.xml` and the notes go to the website.

## Dry run

Open **Actions → Release → Run workflow**. In **Use workflow from**, select the tag (not a branch).
The run builds, signs and notarizes, and uploads the files as an artifact. It does not create a release.
Do not upload the appcast of a dry run to the website: its DMG link points to a release that does not exist.

## Release on your Mac

1. Copy `.env.example` to `.env` and fill in the values. Git ignores `.env`.
   Set `APPLE_ID` and `APPLE_APP_PASSWORD` as in CI. On a Mac you can also use `NOTARY_KEYCHAIN_PROFILE`, and the certificate and Sparkle key in your login keychain.
2. Install create-dmg 1.3.0 (`brew install create-dmg`).
3. Check out the tag with no local changes. Run `Scripts/release.sh`. The files are in `.build/release/`.

`RELEASE_DRY_BUILD=1 Scripts/release.sh` makes an unsigned test build without secrets. Never publish it.

## Rollback

- Bad appcast: upload the previous `appcast.xml` to the website again. Installed apps then stop seeing the update.
- Bad DMG: do not replace the asset. Its EdDSA signature is in the appcast. Upload the previous `appcast.xml` again, fix the problem, and release a new version with a higher build number.
- Do not move or reuse a published tag.

## Changing the Apple Developer account

A new Team ID gives a new Developer ID certificate. Installed apps still accept the update **only if the Sparkle EdDSA key stays the same**.
Sparkle lets one update change the Apple code signing certificate or the EdDSA key, but not both
([Sparkle documentation, "Rotating signing keys"](https://sparkle-project.org/documentation/#rotating-signing-keys)).
So never change `SPARKLE_PUBLIC_ED_KEY` in the same release as the certificate.
