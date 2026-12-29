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
- `Seasons/LedgeScene.swift`: shared by every season but Winter: ledges on windows and the Dock, patches that build up, flying bits, clock-driven effects, `keepBehindWindows` mask, `Boughs` (corner branches), pointer position and speed (read each frame, no permission), `LedgeVisitors` (each season names its `person`, who comes first and then every other visit, stopping near the middle of the Dock; `footing` is how high they stand). `ArtKit.swift` has the drawing helpers, `SeasonPreview.swift` the previews.
- `Seasons/Autumn/`: AutumnScene (leaves, piles with pumpkins and toadstools, gusts of wind, maple branches, mist, harvest moon with geese that stays on while paused), `LeafHeap` (continuous heap of loose leaves that the pointer sweeps along; patches only mark pumpkins and stopping places), AutumnVisitors (squirrel, fox and cub, owl, mouse, child who jumps in the leaves), AutumnArt. Dev: `Nook --render-autumn <folder>`, `Nook --test-seasons autumn`.
- `Seasons/Spring/`: SpringScene (petals, grass and flowers that grow, butterflies that land on them, blossom branches in the top corners, hot-air balloons that stay on while paused), SpringVisitors (hen and chicks, hedgehog, lamb, snail, child who waters the flowers), SpringArt. Dev: `Nook --render-spring <folder>`, `Nook --test-seasons spring`.
- `Seasons/Summer/`: SummerScene (sun, sea with boat and dolphins, bubbles, sand with shells and castles, sunset with fireflies that stays on while paused), SummerVisitors (crab, turtles, flamingo, child with ice cream, beach ball), SummerArt. Dev: `Nook --render-summer <folder>`, `Nook --test-seasons summer`.
- `Seasons/Monsoon/`: MonsoonScene (rain, splashes, puddles, window trickles, lightning, rainbow; effects run on the scene's own clock), `Pool` (standing water drawn by a shader; `depth(at:)` must match the shader), MonsoonVisitors (frogs, ducks, child with umbrella, paper boat, peacock), MonsoonArt. Dev: `Nook --render-monsoon <folder>` (with NOOK_VISITOR_DEMO=1), `Nook --test-seasons`. `Settings.season` picks the season; OverlayController rebuilds the overlays when it changes.
- `Decorations/`: model, store (hit testing, selection box with resize corners and rotate handle, live preview while choosing options in the menu), layer, renderer, options side panel in the menu.
- `Modes/`: Catch the Gift, Snowball Fight, Ski Run (own window), GameHUD, GameIntro (first-time how-to cards), GameOver.
- `PhotoBooth/`: first-person booth in its own window. `BoothWorld` (SceneKit street, booth, curtain, machine, tray; `pose(p)` is the walk; `screenRect` places the SwiftUI screens exactly on the 3D screen), `BoothModel` (stages outside → home → layout → shooting/upload → picking → decorating → printing → done, plus album), `BoothViews`, `BoothCamera` + `Cutout` (Vision person segmentation; backdrop, filter and snow are applied when drawn, so they can be changed later), `Backdrops` (108 pictures in 8 categories from Resources/Backdrops/catalog.json, cut from the owner's own ChatGPT-made sheets; the owner rejected code-drawn backdrops), `ScenePainter` (brushes for album covers and the booth wall), `Decor` (stickers, text, pen; shared by strip and album), `StripRenderer` (layouts, `FrameStyle`), `Album` (one book in ~/Library/Application Support/Nook/Album, page-turn view, PDF). Closing the window forgets photos that weren't downloaded or added to the album. Dev: `Nook --render-photobooth <folder> [photo]` (pictures of every screen), `Nook --test-photobooth <folder>` (live walk/print check). SceneKit omni lights need tiny intensities here (single digits) or everything goes white.
- `Wallpapers/`: library (built-ins from Resources/Wallpapers/catalog.json, user uploads deduplicated against built-ins), manager (click to try on the desktop, Apply to keep), picker. Restore: only pictures that aren't Nook's are saved as the original (kept after restoring; the macOS default is the fallback), and other Spaces are put right as they are visited. Dev: `Nook --test-wallpaper` (changes the real desktop, ends on the original).

## Decisions the owner made

- Menu order: Play Game, Photo Booth, Photo Album, Wallpaper and Decorations come first and are independent of any season; only snow, fog, visitors, fireworks and Pause Snow sit under Winter. Winter's options start folded away; clicking a season turns it on and slides them down (every season works the same) (`SeasonRowView`). Check with `Nook --render-menu <path>`.
- Menu ends with Help, Share Feedback, Quit Nook. No Settings submenu, no usage-stats switch in the menu (tracking is disclosed in PRIVACY.md and on the website).
- Winter app, not a Christmas app; KoiArt (koiart.app) is the closest competitor: don't copy its look or copy.
- Keep answers short and in plain language; explain jargon.
- She tests every change on her Mac and pastes build errors back.
- Don't bundle third-party or watermarked images as built-in wallpapers.

## Analytics (TelemetryDeck)

- App ID `06ECDFA6-A79E-4CA9-95AF-D58E851EF83B`, namespace `com.jyotistudio`, Ingest API v2 (no SDK). Hashed random install ID; never personal data.
- Signals: Nook.firstLaunch, Nook.launched, Nook.stillRunning (30 min), Nook.quit, Nook.ahaMoment (via wallpaper/decoration/game, once), Game.started/Game.ended, Wallpaper.applied/uploaded, Decoration.added/removed, Setting.* (season, snowAmount, fog, visitors, rainAmount, mist, lightning, rainVisitors, rainbow, sunshine, bubbles, waves, beachVisitors, sunset, petals, butterflies, branches, springVisitors, balloons, leaves, autumnMist, gusts, maple, autumnVisitors, moon), NewYear.fireworks, Menu.help/feedback, PhotoBooth.opened, PhotoBooth.saved (kind photo/gif, layout, filter, backdrop), PhotoBooth.uploaded, Album.opened, Album.pageAdded, Album.saved (kind album/page).
- isTestMode is true for builds not in /Applications, or with `defaults write app.nook.Nook analyticsTestMode -bool YES` (her own Mac).
- Dashboard "Nook Adoption": Adoption funnel (firstLaunch → ahaMoment → Game.started) and Daily users.

## Still to do

- Website on Lovable (download button → link above, privacy page from PRIVACY.md, Microsoft Clarity snippet).
- Fill `App/Links.swift` with the website FAQ URL (feedback form is done: https://forms.gle/mb5Vp7p1yrdxLLKr9, made by `scripts/feedback-form.gs`).
- Soft launch to friends; big launch in early January with the New Year fireworks.
