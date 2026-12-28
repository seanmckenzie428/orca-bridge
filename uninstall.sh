#!/bin/sh
# Remove OrcaBridge and the files it created. OrcaSlicer and its profiles are untouched.
set -eu
OS=$(uname -s)
if [ "$OS" = "Darwin" ]; then
    DEST="$HOME/Applications/OrcaBridge.app"
    LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
    pkill -f "$DEST/Contents/MacOS/orca-bridge" 2>/dev/null || true
    if [ -d "$DEST" ]; then
        "$LSREGISTER" -u "$DEST" >/dev/null 2>&1 || true
        rm -rf "$DEST"
    fi
    rm -rf "$HOME/Library/Application Support/OrcaBridge"
    rm -f "$HOME/Library/Logs/OrcaBridge.log"
else
    BIN="$HOME/.local/bin/orca-bridge"
    DESKTOP="$HOME/.local/share/applications/orca-bridge.desktop"
    pkill -f "$BIN" 2>/dev/null || true
    rm -f "$BIN" "$DESKTOP"
    update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
    rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/orca-bridge"
    rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/orca-bridge"
fi
echo "OrcaBridge uninstalled."
