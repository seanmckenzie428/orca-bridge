#!/bin/sh
# Remove OrcaBridge and the files it created. OrcaSlicer and its profiles are not touched.
set -eu
DEST="$HOME/Applications/OrcaBridge.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

pkill -f "$DEST/Contents/MacOS/orca-bridge" 2>/dev/null || true
if [ -d "$DEST" ]; then
    "$LSREGISTER" -u "$DEST" >/dev/null 2>&1 || true
    rm -rf "$DEST"
fi
rm -rf "$HOME/Library/Application Support/OrcaBridge"
rm -f "$HOME/Library/Logs/OrcaBridge.log"
echo "OrcaBridge uninstalled."
