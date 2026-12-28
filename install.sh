#!/bin/sh
# OrcaBridge installer for macOS (Apple Silicon) and Linux (x86-64 / arm64).
# Usage: curl -fsSL https://raw.githubusercontent.com/seanmckenzie428/orca-bridge/main/install.sh | sh
set -eu

REPO="seanmckenzie428/orca-bridge"
VERSION="${ORCA_BRIDGE_VERSION:-latest}"
LOCAL_ARCHIVE="${ORCA_BRIDGE_LOCAL_ARCHIVE:-}"
OS=$(uname -s)
ARCH=$(uname -m)

say() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

case "$OS" in
    Darwin)
        case "$ARCH" in
            arm64) ASSET="OrcaBridge-macOS-arm64.zip" ;;
            x86_64) ASSET="OrcaBridge-macOS-x64.zip" ;;
            *) die "unsupported macOS architecture: $ARCH" ;;
        esac
        ;;
    Linux)
        case "$ARCH" in
            x86_64|amd64) ASSET="OrcaBridge-linux-x64.tar.gz" ;;
            aarch64|arm64) ASSET="OrcaBridge-linux-arm64.tar.gz" ;;
            *) die "unsupported Linux architecture: $ARCH" ;;
        esac
        ;;
    *) die "this installer supports macOS and Linux; use install.ps1 on Windows" ;;
esac

TMP=$(mktemp -d "${TMPDIR:-/tmp}/orcabridge.XXXXXX")
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

if [ -n "$LOCAL_ARCHIVE" ]; then
    ARCHIVE="$LOCAL_ARCHIVE"
    [ -f "$ARCHIVE" ] || die "local archive not found: $ARCHIVE"
else
    command -v curl >/dev/null 2>&1 || die "curl is required"
    if [ "$VERSION" = "latest" ]; then
        URL="https://github.com/$REPO/releases/latest/download/$ASSET"
    else
        URL="https://github.com/$REPO/releases/download/$VERSION/$ASSET"
    fi
    ARCHIVE="$TMP/$ASSET"
    say "Downloading $ASSET ($VERSION)..."
    curl -fsSL --retry 2 "$URL" -o "$ARCHIVE" || die "download failed: $URL"
fi

if [ "$OS" = "Darwin" ]; then
    command -v unzip >/dev/null 2>&1 || die "unzip is required"
    mkdir -p "$TMP/unpack"
    unzip -q "$ARCHIVE" -d "$TMP/unpack"
    APP_SRC="$TMP/unpack/OrcaBridge.app"
    [ -x "$APP_SRC/Contents/MacOS/orca-bridge" ] || die "archive did not contain OrcaBridge.app"
    DEST_DIR="$HOME/Applications"
    DEST="$DEST_DIR/OrcaBridge.app"
    LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
    mkdir -p "$DEST_DIR"
    pkill -f "$DEST/Contents/MacOS/orca-bridge" 2>/dev/null || true
    rm -rf "$DEST"
    ditto "$APP_SRC" "$DEST"
    chmod 755 "$DEST/Contents/MacOS/orca-bridge"
    codesign --force --deep --sign - "$DEST" >/dev/null 2>&1 || true
    "$LSREGISTER" -f "$DEST"
    if "$DEST/Contents/MacOS/orca-bridge" claim; then
        :
    else
        say "Warning: LaunchServices did not confirm the scheme claim. If your browser asks, choose OrcaBridge."
    fi
    say "Installed $DEST"
    say "Log:    $HOME/Library/Logs/OrcaBridge.log"
    say "Models: $HOME/Library/Application Support/OrcaBridge/models"
    say "Click 'Open in Bambu Studio' on MakerWorld; OrcaBridge will handle it."
    exit 0
fi

# Linux
command -v tar >/dev/null 2>&1 || die "tar is required"
mkdir -p "$TMP/unpack"
tar -xzf "$ARCHIVE" -C "$TMP/unpack"
BIN_SRC="$TMP/unpack/orca-bridge"
[ -f "$BIN_SRC" ] || BIN_SRC=$(find "$TMP/unpack" -type f -name orca-bridge | head -n 1)
[ -n "${BIN_SRC:-}" ] && [ -f "$BIN_SRC" ] || die "archive did not contain the orca-bridge executable"

BIN_DIR="$HOME/.local/bin"
BIN="$BIN_DIR/orca-bridge"
APPS="$HOME/.local/share/applications"
DESKTOP="$APPS/orca-bridge.desktop"
mkdir -p "$BIN_DIR" "$APPS"
install -m 755 "$BIN_SRC" "$BIN"

cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=OrcaBridge
Comment=Open MakerWorld Bambu Studio links in OrcaSlicer
Exec="$BIN" %u
Terminal=false
NoDisplay=true
MimeType=x-scheme-handler/bambustudio;x-scheme-handler/bambustudioopen;
EOF
chmod 644 "$DESKTOP"
update-desktop-database "$APPS" >/dev/null 2>&1 || true
if command -v xdg-mime >/dev/null 2>&1; then
    xdg-mime default orca-bridge.desktop x-scheme-handler/bambustudio >/dev/null 2>&1 || true
    xdg-mime default orca-bridge.desktop x-scheme-handler/bambustudioopen >/dev/null 2>&1 || true
else
    say "Warning: xdg-mime was not found. Install xdg-utils so bambustudio:// links reach OrcaBridge."
fi
say "Installed $BIN"
say "Desktop handler: $DESKTOP"
say "Log:    ${XDG_STATE_HOME:-$HOME/.local/state}/orca-bridge/orca-bridge.log"
say "Models: ${XDG_DATA_HOME:-$HOME/.local/share}/orca-bridge/models"
say "Optional: install zenity to see GUI error dialogs; errors are always logged."
say "Make sure OrcaSlicer is installed (orca-slicer on PATH, or set ORCA_BRIDGE_ORCA_APP)."
