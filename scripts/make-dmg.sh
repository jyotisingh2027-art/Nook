#!/bin/bash
# Builds Nook for every Mac (Apple silicon and Intel) and packs it into dist/Nook.dmg,
# the file people download. Run it from Terminal:  ./scripts/make-dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
echo "Building Nook $VERSION for Apple silicon…"
swift build -c release --triple arm64-apple-macosx13.0
ARM="$(swift build -c release --triple arm64-apple-macosx13.0 --show-bin-path)/Nook"

BIN=$(mktemp -d)/Nook
echo "Building Nook $VERSION for Intel…"
if swift build -c release --triple x86_64-apple-macosx13.0; then
    INTEL="$(swift build -c release --triple x86_64-apple-macosx13.0 --show-bin-path)/Nook"
    lipo -create "$ARM" "$INTEL" -output "$BIN"
    echo "Made one app that runs on both kinds of Mac."
else
    echo "Couldn't build for Intel Macs, so this Nook.dmg works on Apple silicon Macs only."
    cp "$ARM" "$BIN"
fi

# Put the app together in a private temp folder (iCloud labels on the Desktop upset code signing).
STAGE=$(mktemp -d)
APP="$STAGE/Nook.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Nook"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R Resources/Wallpapers "$APP/Contents/Resources/Wallpapers"
xattr -cr "$APP"
codesign --force --sign - "$APP" >/dev/null

# The window people see when they open Nook.dmg: Nook, a shortcut to Applications, and a tip.
ln -s /Applications "$STAGE/Applications"
cat > "$STAGE/If Nook won't open.txt" <<'TIP'
Drag Nook into the Applications folder.

The first time you open it, macOS may say Nook can't be checked, because Nook
is made by an independent developer and isn't registered with Apple yet.

To open it:
1. Open your Applications folder.
2. Right-click Nook and choose Open, then click Open again.

If that doesn't work: open System Settings, go to Privacy & Security,
scroll down and click "Open Anyway" next to Nook.

After the first time, Nook opens normally and its eyes appear in your menu bar.
TIP

mkdir -p dist
rm -f dist/Nook.dmg
hdiutil create -volname "Nook" -srcfolder "$STAGE" -ov -format UDZO -quiet dist/Nook.dmg
rm -rf "$STAGE" "$(dirname "$BIN")"
echo ""
echo "Done: dist/Nook.dmg ($(du -h dist/Nook.dmg | cut -f1)), version $VERSION"
open -R dist/Nook.dmg
