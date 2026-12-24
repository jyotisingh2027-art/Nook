#!/bin/bash
# Builds Nook for every Mac (Apple silicon and Intel) and packs it into dist/Nook.dmg, the file
# people download. Opening it shows the Nook install window: Nook on the left, Applications on
# the right and an arrow between them, so people drag Nook straight across.
# Run it from Terminal:  ./scripts/make-dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
echo "Building Nook $VERSION for Apple silicon…"
swift build -c release --triple arm64-apple-macosx13.0
ARM="$(swift build -c release --triple arm64-apple-macosx13.0 --show-bin-path)/Nook"

WORK=$(mktemp -d)
BIN="$WORK/Nook"
echo "Building Nook $VERSION for Intel…"
if swift build -c release --triple x86_64-apple-macosx13.0; then
    INTEL="$(swift build -c release --triple x86_64-apple-macosx13.0 --show-bin-path)/Nook"
    lipo -create "$ARM" "$INTEL" -output "$BIN"
    echo "Made one app that runs on both kinds of Mac."
else
    echo "Couldn't build for Intel Macs, so this Nook.dmg works on Apple silicon Macs only."
    cp "$ARM" "$BIN"
fi

# The app, put together in a private temp folder (iCloud labels on the Desktop upset code signing).
STAGE="$WORK/stage"
APP="$STAGE/Nook.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$STAGE/.background"
cp "$BIN" "$APP/Contents/MacOS/Nook"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R Resources/Wallpapers "$APP/Contents/Resources/Wallpapers"
cp -R Resources/Backdrops "$APP/Contents/Resources/Backdrops"
iconutil -c icns Resources/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
xattr -cr "$APP"
codesign --force --sign - "$APP" >/dev/null

# The install window: the snowy background (sharp on Retina screens too) and a shortcut to Applications.
tiffutil -cathidpicheck Resources/dmg/background.png Resources/dmg/background@2x.png \
    -out "$STAGE/.background/background.tiff" >/dev/null 2>&1
ln -s /Applications "$STAGE/Applications"

# Make a writable disk, lay out its window in Finder, then compress it.
VOLNAME="Nook"
RW="$WORK/rw.dmg"
for old in /Volumes/"$VOLNAME"*; do [ -d "$old" ] && hdiutil detach "$old" -quiet -force || true; done
hdiutil create -volname "$VOLNAME" -srcfolder "$STAGE" -fs HFS+ -format UDRW -ov -quiet "$RW"
MOUNT=$(hdiutil attach "$RW" -readwrite -noverify -noautoopen | grep -o '/Volumes/.*$' | head -1)

# The disk's own icon: the Nook logo.
cp "$APP/Contents/Resources/AppIcon.icns" "$MOUNT/.VolumeIcon.icns"
xattr -wx com.apple.FinderInfo "0000000000000000040000000000000000000000000000000000000000000000" "$MOUNT"

echo "Laying out the install window (macOS may ask to let Terminal control Finder: click OK)…"
LAYOUT_SCRIPT="$WORK/layout.applescript"
cat > "$LAYOUT_SCRIPT" <<APPLESCRIPT
tell application "Finder"
    tell disk "$(basename "$MOUNT")"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {200, 120, 860, 548}
        set opts to the icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to 128
        set text size of opts to 14
        set background picture of opts to file ".background:background.tiff"
        set position of item "Nook.app" of container window to {165, 200}
        set position of item "Applications" of container window to {495, 200}
        update without registering applications
        delay 2
        close
    end tell
end tell
APPLESCRIPT
osascript "$LAYOUT_SCRIPT" & LAYOUT_PID=$!
( sleep 60; kill "$LAYOUT_PID" 2>/dev/null ) & WATCH_PID=$!
if wait "$LAYOUT_PID"; then kill "$WATCH_PID" 2>/dev/null || true
else echo "Couldn't arrange the window with Finder; the installer works, just without the custom layout."; fi

sync
hdiutil detach "$MOUNT" -quiet || hdiutil detach "$MOUNT" -force -quiet
mkdir -p dist
rm -f dist/Nook.dmg
hdiutil convert "$RW" -format UDZO -imagekey zlib-level=9 -quiet -o dist/Nook.dmg
rm -rf "$WORK"

# Show the Nook logo on the .dmg file itself on this Mac too.
osascript -l JavaScript -e 'ObjC.import("AppKit");
  var icon = $.NSImage.alloc.initWithContentsOfFile("Resources/AppIcon.iconset/icon_512x512@2x.png");
  $.NSWorkspace.sharedWorkspace.setIconForFileOptions(icon, "'"$PWD"'/dist/Nook.dmg", 0);' >/dev/null 2>&1 || true

echo ""
echo "Done: dist/Nook.dmg ($(du -h dist/Nook.dmg | cut -f1)), version $VERSION"
[ -z "${CI:-}" ] && open dist/Nook.dmg || true
