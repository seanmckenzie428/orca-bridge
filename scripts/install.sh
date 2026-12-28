#!/bin/sh
# Install OrcaBridge for the current user and make it the handler for the two Bambu Studio URL
# schemes used by MakerWorld's "Open in Bambu Studio" button.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
APP_SRC="$ROOT/dist/OrcaBridge.app"

if [ ! -x "$APP_SRC/Contents/MacOS/orca-bridge" ]; then
    sh "$ROOT/scripts/build-app.sh"
fi

DEST_DIR="$HOME/Applications"
DEST="$DEST_DIR/OrcaBridge.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

mkdir -p "$DEST_DIR"
# Stop only a running copy of OrcaBridge, never OrcaSlicer itself.
pkill -f "$DEST/Contents/MacOS/orca-bridge" 2>/dev/null || true
rm -rf "$DEST"
ditto "$APP_SRC" "$DEST"
chmod 755 "$DEST/Contents/MacOS/orca-bridge"
codesign --force --deep --sign - "$DEST" >/dev/null 2>&1 || true

"$LSREGISTER" -f "$DEST"
if "$DEST/Contents/MacOS/orca-bridge" claim; then
    :
else
    echo "Warning: LaunchServices did not confirm the scheme claim. The app is registered;" >&2
    echo "the browser may ask once which application to use for bambustudioopen:// links." >&2
fi

echo "Installed $DEST"
echo "Log:    $HOME/Library/Logs/OrcaBridge.log"
echo "Models: $HOME/Library/Application Support/OrcaBridge/models"
echo "Click 'Open in Bambu Studio' on MakerWorld; OrcaBridge will fetch the model, strip the"
echo "Bambu print presets, and open the result in OrcaSlicer."
