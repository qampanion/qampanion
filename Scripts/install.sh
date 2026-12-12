#!/bin/sh
# Install Qampanion for AI agents.
# Usage: curl -fsSL https://raw.githubusercontent.com/qampanion/qampanion/main/Scripts/install.sh | sh -s -- --platform ios|android|both
set -eu

APPCAST_URL="https://qampanion.com/releases/appcast.xml"
LATEST_DMG_URL="https://github.com/qampanion/qampanion/releases/latest/download/Qampanion.dmg"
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
    echo "Usage: curl -fsSL https://raw.githubusercontent.com/qampanion/qampanion/main/Scripts/install.sh | sh -s -- --platform ios|android|both" >&2
}

platform=""
while [ $# -gt 0 ]; do
    case "$1" in
        --platform)
            if [ $# -lt 2 ]; then
                echo "Error: --platform needs a value (ios, android, or both)." >&2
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
    both)
        platforms_label="ios, android"
        ;;
    *)
        echo "Error: --platform is required and must be ios, android, or both." >&2
        usage
        exit 1
        ;;
esac

step="downloading Qampanion"
echo "==> Downloading Qampanion"
dmg_url=$(curl -fsSL --max-time 30 "$APPCAST_URL" 2>/dev/null | grep -o 'enclosure url="[^"]*"' | head -1 | cut -d'"' -f2 || true)
if [ -z "$dmg_url" ]; then
    echo "Could not read the download link from $APPCAST_URL. Using the latest GitHub release."
    dmg_url="$LATEST_DMG_URL"
fi

tmp_dir=$(mktemp -d)
dmg_file="$tmp_dir/Qampanion.dmg"
curl -fSL -o "$dmg_file" "$dmg_url"

step="installing Qampanion.app"
echo "==> Installing Qampanion.app"
mount_dir="$tmp_dir/mount"
mkdir -p "$mount_dir"
if pgrep -x Qampanion >/dev/null 2>&1; then
    echo "Qampanion was running. It is now closed."
    pkill -x Qampanion || true
    sleep 2
fi
hdiutil attach -nobrowse -quiet -mountpoint "$mount_dir" "$dmg_file"
rm -rf "$APP_PATH"
ditto "$mount_dir/Qampanion.app" "$APP_PATH"
hdiutil detach -quiet "$mount_dir"
mount_dir=""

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
case "$platform" in
    ios)
        "$BIN_DIR/qampanion" install-dependencies --platform apple
        "$BIN_DIR/qampanion" install-runtime --os ios
        ;;
    android)
        "$BIN_DIR/qampanion" install-dependencies --platform android
        "$BIN_DIR/qampanion" install-runtime --os android
        ;;
    both)
        "$BIN_DIR/qampanion" install-dependencies --platform apple
        "$BIN_DIR/qampanion" install-runtime --os ios
        "$BIN_DIR/qampanion" install-dependencies --platform android
        "$BIN_DIR/qampanion" install-runtime --os android
        ;;
esac

echo
echo "Qampanion and dependencies are installed successfully."
echo
echo "Next steps for the AI agent:"
echo "1. Add the MCP server (stdio): /Applications/Qampanion.app/Contents/MacOS/QampanionMCP"
echo "   If the MCP tools are not available after that, ask the user to restart the agent session."
echo "2. Load the Qampanion skill."
echo "3. Call check_dependencies. Make sure the selected platforms are healthy."
echo "4. Create a device for each selected platform: $platforms_label."
echo "5. Tell the user which devices are ready."
