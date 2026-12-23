# Nook: notes for Claude

Nook is a free macOS menu-bar app (Swift + SpriteKit, Swift Package, no Xcode project) by Jyoti Kumari Singh. It draws a winter scene over the desktop: snow that piles up on windows and the Dock, winter visitors, decorations, wallpapers, three games and New Year fireworks.

## Building and running

- Build and run locally: `./scripts/run.sh` (uses `scripts/build.sh`; ad-hoc signed; output `build/Nook.app`).
- Installer: `./scripts/make-dmg.sh` → `dist/Nook.dmg` (universal arm64 + x86_64, Finder-styled install window: white background, Nook icon, arrow, Applications).
- Releases: GitHub Actions workflow `.github/workflows/release.yml` (macos-latest). Run it from Actions → Release Nook → Run workflow with a tag like `v0.2.0` (or push a `v*` tag). It builds Nook.dmg and publishes the release. Bump `CFBundleShortVersionString` in `Resources/Info.plist` first.
- Public download link: https://github.com/jyotisingh2027-art/Nook/releases/latest/download/Nook.dmg
- Bundle ID `app.nook.Nook`; minimum macOS 13. LSUIElement (menu bar only).

## Code map (Sources/Nook)

- `App/`: AppDelegate, StatusMenuController (the menu), Settings, Analytics (TelemetryDeck), LoginItem (open at login, turned on once from /Applications), Links (Help / Share Feedback URLs).
- `Core/`: OverlayController and OverlayWindow (one transparent non-activating panel per screen at Dock level + 1; mouse capture toggled by hit tests), DockInfo, PowerMonitor.
- `Seasons/Winter/`: WinterScene, snow piles, WinterVisitors (snow plough with fountain spray emitters, shoveller, reindeer, bunnies), WinterFog, NewYear (fireworks).
- `Decorations/`: model, store (hit testing, selection box with resize corners and rotate handle, live preview while choosing options in the menu), layer, renderer, options side panel in the menu.
- `Modes/`: Catch the Gift, Snowball Fight, Ski Run (own window), GameHUD, GameIntro (first-time how-to cards), GameOver.
- `PhotoBooth/`: Photo Booth window (cabin you click into → layout → camera with countdown, filters and optional snow → pick favourites → frame colour, stickers, pen → download PNG strip or GIF to ~/Downloads). Camera runs only on the camera screen; closing the window forgets undownloaded photos. Dev preview: `Nook --render-photobooth <folder>`.
- `Wallpapers/`: library (built-ins from Resources/Wallpapers/catalog.json, user uploads deduplicated against built-ins), manager (click to try on the desktop, Apply to keep), picker.

## Decisions the owner made

- Menu ends with Help, Share Feedback, Quit Nook. No Settings submenu, no usage-stats switch in the menu (tracking is disclosed in PRIVACY.md and on the website).
- Winter app, not a Christmas app; KoiArt (koiart.app) is the closest competitor: don't copy its look or copy.
- Keep answers short and in plain language; explain jargon.
- She tests every change on her Mac and pastes build errors back.
- Don't bundle third-party or watermarked images as built-in wallpapers.

## Analytics (TelemetryDeck)

- App ID `06ECDFA6-A79E-4CA9-95AF-D58E851EF83B`, namespace `com.jyotistudio`, Ingest API v2 (no SDK). Hashed random install ID; never personal data.
- Signals: Nook.firstLaunch, Nook.launched, Nook.stillRunning (30 min), Nook.quit, Nook.ahaMoment (via wallpaper/decoration/game, once), Game.started/Game.ended, Wallpaper.applied/uploaded, Decoration.added/removed, Setting.*, NewYear.fireworks, Menu.help/feedback, PhotoBooth.opened, PhotoBooth.saved (kind photo/gif, layout, filter).
- isTestMode is true for builds not in /Applications, or with `defaults write app.nook.Nook analyticsTestMode -bool YES` (her own Mac).
- Dashboard "Nook Adoption": Adoption funnel (firstLaunch → ahaMoment → Game.started) and Daily users.

## Still to do

- Website on Lovable (download button → link above, privacy page from PRIVACY.md, Microsoft Clarity snippet).
- Fill `App/Links.swift` with the website FAQ URL (feedback form is done: https://forms.gle/mb5Vp7p1yrdxLLKr9, made by `scripts/feedback-form.gs`).
- Soft launch to friends; big launch in early January with the New Year fireworks.
