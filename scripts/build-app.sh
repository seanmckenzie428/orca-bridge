#!/bin/sh
# Build OrcaBridge.app from the Blood sources. Requires Blood 0.0.25 and macOS.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

if ! command -v blood >/dev/null 2>&1; then
    if [ -x "$HOME/.blood/bin/blood" ]; then
        PATH="$HOME/.blood/bin:$PATH"
        export PATH
    else
        echo "blood was not found. Install it from https://github.com/anomalyco/blood first." >&2
        exit 1
    fi
fi

APP="$ROOT/dist/OrcaBridge.app"
STAGE="$ROOT/dist/.OrcaBridge.app.staging"
rm -rf "$STAGE"
mkdir -p "$STAGE/Contents/MacOS"

blood build orca_bridge.main -o "$STAGE/Contents/MacOS/orca-bridge"
cp "$ROOT/Resources/Info.plist" "$STAGE/Contents/Info.plist"
chmod 755 "$STAGE/Contents/MacOS/orca-bridge"
codesign --force --deep --sign - "$STAGE" >/dev/null 2>&1 || true
rm -rf "$APP"
mv "$STAGE" "$APP"
echo "built $APP"
