# Nook

A cozy desktop overlay for macOS. Seasonal weather and little toys live on top of your real desktop. Version 1 is winter.

- Gentle snowfall that settles on the tops of your windows and the Dock
- Winter fog (Off, Low, Medium or High): soft mist drifting low across the desktop, clearing away from your windows
- The menu starts with the all-year things (games, Photo Booth, Photo Album, wallpaper, decorations), then the seasons: Winter holds snow, fog, visitors and Pause Snow; Monsoon holds rain, mist, lightning, rainy visitors, a rainbow and Pause Rain; Summer holds sunshine, bubbles, sea waves, beach visitors, a sunset with fireflies and Pause Summer; Spring holds cherry blossom, butterflies, flowers, spring visitors, hot-air balloons and Pause Spring; Autumn holds falling leaves, mist, gusts of wind, autumn visitors, a harvest moon with geese and Pause Autumn. Click a season to turn it on
- Winter visitors: reindeer and bunnies wander by, and as soon as snow piles up a snow clearer comes, either a person with a shovel or a little snow plough tractor (with a flashing beacon) that drives along the Dock pushing the snow off
- Snow fits the Dock edge to edge if you allow it: choose **Fit Dock Snow Exactly…** in the menu and turn on Nook under System Settings → Privacy & Security → Accessibility (Nook only uses this to measure the Dock). Without it, Nook estimates the Dock's width
- Fling or resize a window and its snow flies off. Close one and its snow tumbles down
- Snow stays out of your open windows, and clicks always go through to your apps
- 12 built-in winter wallpapers (cozy rooms, night cottages, dusk views and village streets), plus your own photos or videos. Each wallpaper is listed once: an uploaded copy of a built-in one is not shown twice
- Wallpaper picker in three parts: ready-made winter **Wallpapers**, **Plain** backdrops to decorate yourself (any catalog entry with the category "Plain"), and **Your own** with an Upload from your Mac tile for any photo or video
- Desktop decorations (Christmas trees, snowmen, string lights, wreaths and more) you design right from the menu: hover over one in Decorations to see every choice for it as pictures, pick what you like, then Add to Desktop. To remove one, click it and press the red ✕ on its corner (or press Delete, or right-click → Remove)
- **Catch the Gift** mode: every so often a glowing gift drifts down with the snow. Click it before it lands to catch it. Keep a streak going and gifts fall a little faster; catches unlock the six Surprise Extras decorations (1, 3, 6, 10, 15 and 21 gifts). Your score and best streak show in the menu Watch out for yetis: they burst in from any edge of the screen (the sides, the top or along the bottom) and bound through the air to snatch gifts before you do, then run off with them (click one to chase it off). The pack grows as the game speeds up, one more yeti every 10 points, up to 4 at once
- **Snowball Fight** mode: cheeky snowmen pop up on top of your windows, the Dock or the bottom of the screen and lob snowballs at you. Incoming snowballs swell as they get closer and splat on your screen, then slide down and melt. Click a snowman to throw one back (bonk!), hold ⌥ Option and click to throw anywhere, or click an incoming snowball to swat it away. If you move or close the window a snowman is standing on, it tumbles off. Note: while you hold Option in this mode, clicks go to Nook instead of your apps. You have 5 lives and a score: a bonk is 10 points, plus 5 for each bonk in a row (up to 30); a block is 5; each splat costs a life. Snowmen come quicker and throw faster as your score climbs, and a Game Over card shows your best game
- **Ski Run** (Play Game → Ski Run): race down a snowy mountain while it snows, seen from behind your skier with the peaks on the horizon, in its own window (it can go full screen). Steer with the mouse or ← →, tuck with ↓ to go faster, slow down with ↑, hop with Space or a click, pause with Esc. Dodge pines and rocks (3 lives), fly off jumps (+50), ski through slalom gates (+25, more for gates in a row), grab gifts (+30) and outrun the yeti chasing you from behind (+100). You score a point per metre, the run gets faster the further you go, and your best score is saved
- **Photo Booth**: walk up to a 3D booth on a snowy street, the curtain opens and you step inside. Take photos with a countdown or use your own, choose from 108 backdrops in 8 categories (parties, winter holidays, cultural festivals, romance, nature, travel, everyday, playful), pick your favourites, add a frame, filter, stickers, text and doodles, then watch the strip print. Download it (PNG or moving GIF) or add it to your album
- **Photo Album**: a book of your strips with your own title, name, colour and theme. Write, draw and put stickers on every page, turn the pages, and download the whole book as a PDF. Photos never leave your Mac
- Each game shows a short How to play card the first time you play it (the game waits until you close it); after that, the ⓘ button beside the hearts opens it any time
- Light on battery: it pauses for full-screen apps and when the screen sleeps, and shows fewer flakes on battery

Free, with no accounts. Your photos, decorations and settings stay on your Mac; Nook only sends [anonymous usage counts](#anonymous-usage-stats).

## Build it yourself

You need macOS 13 or later and Apple's Command Line Tools (`xcode-select --install`). Xcode is not needed.

```bash
./scripts/run.sh
```

This builds `build/Nook.app` and opens it. Nook lives in the menu bar (the eye icon).

## Project layout

- `Sources/Nook/Core`: the see-through overlay, window tracking, Dock and power detection
- `Sources/Nook/Seasons`: season scenes (`Winter/` today; new seasons plug in through the `Season` protocol)
- `Sources/Nook/Decorations`: decoration art, the editor panel, dragging and saving
- `Sources/Nook/Modes`: playful modes (`CatchTheGift/`, `SnowballFight/`, and shared effects in `ModeEffects.swift`)
- `Sources/Nook/Wallpapers`: the wallpaper library, picker and video wallpapers
- `Resources/Wallpapers`: the wallpaper images that come with Nook

## Anonymous usage stats

Nook sends anonymous usage counts to [TelemetryDeck](https://telemetrydeck.com), a privacy-first analytics service, so we can see how Nook is used and what to improve: that Nook was opened, still running, or quit; which game was played and its score; which built-in wallpaper was picked; which decorations were added or removed; and changes to snow, fog and visitors. Each count comes with the Nook and macOS versions, the Mac's chip type and language.

Each Mac gets a random ID the first time Nook runs, hashed before it's sent. Nook never sends names, emails, file names, your own photos, screen contents or anything you type.

See [PRIVACY.md](PRIVACY.md) for the full privacy policy.

## Getting Nook back after quitting

Nook lives in your menu bar. If you quit it, open it again from Spotlight (Command-Space, type Nook), Launchpad or your Applications folder. The first time Nook runs from Applications it sets itself to open when you log in, so it also starts by itself after a restart. To stop that, remove Nook under System Settings → General → Login Items.

## New Year fireworks

All of January, the first time you're at your Mac with Nook running (you unlock or wake it, open Nook, or are using it at midnight on New Year's Eve), fireworks fill the desktop for about 15 seconds with "Happy New Year". It plays once per Mac per year, never while the screen is locked or a game is on. People who download Nook in January see it on their first day. Watch it again with **Replay New Year Fireworks** in the menu.

To try it before January: `defaults write app.nook.Nook newYearTest -bool YES`, then quit and reopen Nook. To see it again: `defaults delete app.nook.Nook newYearShownFor`. To stop testing: `defaults delete app.nook.Nook newYearTest`.

## Releasing a new version

1. Change `CFBundleShortVersionString` in `Resources/Info.plist` (for example to `0.2.0`).
2. On GitHub, open **Actions → Release Nook → Run workflow**, type the version tag (for example `v0.2.0`) and click **Run workflow**. (Or push a matching tag from your Mac: `git tag v0.2.0 && git push origin v0.2.0`.)

GitHub then builds Nook.dmg on its own Mac and publishes the release by itself (see the Actions tab). The download link always points at the newest one: https://github.com/jyotisingh2027-art/Nook/releases/latest/download/Nook.dmg
