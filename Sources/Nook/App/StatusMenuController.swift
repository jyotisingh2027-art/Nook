import AppKit

/// The snowflake icon in the menu bar and its menu.
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    /// Opens the Nook menu under its icon, so people can see where Nook lives.
    func showMenu() {
        statusItem.button?.performClick(nil)
    }

    /// Developer preview (`Nook --render-menu <path>`): opens the menu, clicks Winter twice and draws each step.
    static func renderMenu(to path: String) {
        _ = NSApplication.shared
        let me = StatusMenuController(overlay: OverlayController(season: WinterSeason()))
        me.menu.appearance = NSAppearance(named: .aqua)
        setbuf(stdout, nil)
        func look(_ name: String) {
            for w in NSApp.windows where w.isVisible && w.frame.height > 200 {
                guard let v = w.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
                v.cacheDisplay(in: v.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path + "-\(name).png"))
            }
            print(name + ":", me.menu.items.filter { !$0.isHidden && !$0.isSeparatorItem }.map(\.title))
        }
        let steps: [(Double, () -> Void)] = [(0.8, { look("closed") }), (0.9, { me.seasons[Settings.shared.season]?.row.onClick() }), (1.6, { look("open") }),
                                             (1.7, { me.seasons[Settings.shared.season]?.row.onClick() }), (2.4, { look("closed-again"); me.menu.cancelTracking() })]
        for (delay, step) in steps { RunLoop.main.add(Timer(timeInterval: delay, repeats: false) { _ in step() }, forMode: .common) }
        me.menu.popUp(positioning: nil, at: NSPoint(x: 300, y: 850), in: nil)
    }
    private let overlay: OverlayController
    private let menu = NSMenu()
    /// Each season that's ready: its row, the options that slide out under it, and its Pause item.
    private struct SeasonPart { let row: SeasonRowView; let item: NSMenuItem; let drawer: [NSMenuItem]; let pause: NSMenuItem }
    private var seasons: [SeasonChoice: SeasonPart] = [:]
    private var drawerTimer: Timer?
    private var openDrawerNext: SeasonChoice?

    init(overlay: OverlayController) {
        self.overlay = overlay
        super.init()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()
        NotificationCenter.default.addObserver(forName: Settings.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.updateIcon()
        }
    }

    private func updateIcon() {
        let paused = Settings.shared.isPaused
        // The two eyes from the Nook logo; they close while Nook is paused.
        statusItem.button?.image = Self.logoEyes(closed: paused)
        statusItem.button?.imageScaling = .scaleNone
        statusItem.button?.appearsDisabled = paused
    }

    /// The two "OO" eyeballs from the Nook logo. When paused, the eyes are closed.
    static func logoEyes(closed: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 31, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()
            for cx in [8.0, 23.0] as [CGFloat] {
                let cy: CGFloat = 9
                if closed {
                    // A sleepy closed eye: a soft downward curve.
                    let lid = NSBezierPath()
                    lid.move(to: NSPoint(x: cx - 6, y: cy + 1))
                    lid.curve(to: NSPoint(x: cx + 6, y: cy + 1),
                              controlPoint1: NSPoint(x: cx - 3, y: cy - 4.5), controlPoint2: NSPoint(x: cx + 3, y: cy - 4.5))
                    lid.lineWidth = 2.4
                    lid.lineCapStyle = .round
                    lid.stroke()
                    continue
                }
                // The "O": a thick ring, heavier at the bottom-left, like the logo.
                let ring = NSBezierPath(ovalIn: NSRect(x: cx - 7.3, y: cy - 7, width: 14.6, height: 14))
                ring.append(NSBezierPath(ovalIn: NSRect(x: cx - 3.9, y: cy - 3.6, width: 9, height: 9)))
                ring.windingRule = .evenOdd
                ring.fill()
                // The little shine in the upper right.
                NSBezierPath(ovalIn: NSRect(x: cx + 1.9, y: cy + 1.9, width: 3.6, height: 3.6)).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Nook"
        return image
    }

    // Rebuild the menu each time it opens so check marks are always current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        drawerTimer?.invalidate()
        menu.removeAllItems()
        menu.minimumWidth = 0
        let settings = Settings.shared

        let headerText = settings.mode.isGame
            ? "Nook · \(settings.gamePaused ? "Paused" : "Playing") \(settings.mode.title)" : "Nook"
        let header = NSMenuItem(title: headerText,
                                action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        // First the things that work all year: games, photos, wallpaper and decorations.
        // Each season's own things are gathered in `winter`, `spring`, `summer`, `monsoon` and `autumn`, and listed under their headings below.
        let winter = NSMenu(), spring = NSMenu(), summer = NSMenu(), monsoon = NSMenu(), autumn = NSMenu()
        func icon(_ symbol: String) -> NSImage? { NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }

        // Play Game
        let gameItem = NSMenuItem(title: "Play Game", action: nil, keyEquivalent: "")
        let gameMenu = NSMenu()
        for mode in AppMode.allCases where mode.isGame {
            let item = NSMenuItem(title: mode.title, action: #selector(pickMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = settings.mode == mode ? .on : .off
            gameMenu.addItem(item)
        }
        // Ski Run plays in its own window rather than on the desktop.
        let ski = NSMenuItem(title: "Ski Run", action: #selector(openSkiRun), keyEquivalent: "")
        ski.target = self
        let skiBest = SkiStats.shared.bestScore
        ski.toolTip = skiBest > 0 ? "Race down a snowy mountain. Your best score: \(skiBest)" : "Race down a snowy mountain in its own window."
        gameMenu.addItem(ski)
        // While a ski run is going, it can be paused or ended from here too.
        let skiRun = SkiRunController.shared
        if skiRun.isInRun {
            gameMenu.addItem(.separator())
            let pause = NSMenuItem(title: skiRun.isRunPaused ? "Resume Ski Run" : "Pause Ski Run",
                                   action: #selector(toggleSkiPause), keyEquivalent: "")
            pause.target = self
            pause.image = NSImage(systemSymbolName: skiRun.isRunPaused ? "play.fill" : "pause.fill", accessibilityDescription: nil)
            gameMenu.addItem(pause)
            let end = NSMenuItem(title: "End Ski Run", action: #selector(endSkiRun), keyEquivalent: "")
            end.target = self
            end.image = NSImage(systemSymbolName: "stop.fill", accessibilityDescription: nil)
            gameMenu.addItem(end)
        }
        if settings.mode.isGame {
            gameMenu.addItem(.separator())
            let pause = NSMenuItem(title: settings.gamePaused ? "Resume Game" : "Pause Game",
                                   action: #selector(toggleGamePause), keyEquivalent: "")
            pause.target = self
            pause.image = NSImage(systemSymbolName: settings.gamePaused ? "play.fill" : "pause.fill", accessibilityDescription: nil)
            gameMenu.addItem(pause)
            let end = NSMenuItem(title: "End Game", action: #selector(endGame), keyEquivalent: "")
            end.target = self
            end.image = NSImage(systemSymbolName: "stop.fill", accessibilityDescription: nil)
            gameMenu.addItem(end)
        }
        gameItem.submenu = gameMenu
        gameItem.image = icon("gamecontroller.fill")
        menu.addItem(gameItem)

        // Catch the Gift score
        if settings.mode == .catchGift {
            let stats = GiftStats.shared
            let hearts = String(repeating: "♥︎", count: stats.lives) + String(repeating: "♡", count: GiftStats.maxLives - stats.lives)
            var lines = [stats.inGame ? "Score: \(stats.score)   ·   Lives: \(hearts)   ·   Best game: \(stats.bestGame)"
                                      : "Best game: \(stats.bestGame)",
                         "All-time gifts caught: \(stats.caught)   ·   Best streak: \(stats.bestStreak)"]
            if let left = stats.catchesToNextUnlock {
                lines.append(left == 1 ? "Next surprise: 1 more catch" : "Next surprise: \(left) more catches")
            } else {
                lines.append("Every surprise unlocked!")
            }
            if stats.impsShooed + stats.giftsStolen > 0 {
                lines.append("Yeti: chased off \(stats.impsShooed)   ·   gifts stolen \(stats.giftsStolen)")
            }
            if settings.isPaused { lines.append("Resume the \(settings.season.weather.lowercased()) to keep playing") }
            addInfo(lines, to: menu)
        }

        // Snowball Fight score and controls
        if settings.mode == .snowballFight {
            let stats = SnowballStats.shared
            let hearts = String(repeating: "♥︎", count: stats.lives) + String(repeating: "♡", count: SnowballStats.maxLives - stats.lives)
            var lines = [
                stats.inGame ? "Score: \(stats.score)   ·   Lives: \(hearts)   ·   Best game: \(stats.bestGame)"
                             : "Best game: \(stats.bestGame)   ·   Best streak: \(stats.bestStreak)",
                "Bonk = 10 points, +5 for each bonk in a row (up to 30). Block = 5. A splat costs a life.",
                "All-time: bonked \(stats.bonked)   ·   blocked \(stats.blocked)   ·   splats taken \(stats.splatted)",
                "Click a snowman to throw. Hold ⌥ Option and click to throw anywhere.",
                "Click an incoming snowball to swat it away."
            ]
            if settings.isPaused { lines.append("Resume the \(settings.season.weather.lowercased()) to keep playing") }
            addInfo(lines, to: menu)
        }

        // Photo Booth opens in its own window.
        let booth = NSMenuItem(title: "Photo Booth", action: #selector(openPhotoBooth), keyEquivalent: "")
        booth.target = self
        booth.image = NSImage(systemSymbolName: "camera.fill", accessibilityDescription: nil)
        booth.toolTip = "Take photo strips with your camera, decorate them and download them."
        menu.addItem(booth)
        let album = NSMenuItem(title: "Photo Album", action: #selector(openPhotoAlbum), keyEquivalent: "")
        album.target = self
        album.image = NSImage(systemSymbolName: "book.fill", accessibilityDescription: nil)
        album.toolTip = "Open the book of photo strips you've kept."
        menu.addItem(album)

        // Wallpaper
        let wallItem = NSMenuItem(title: "Wallpaper", action: nil, keyEquivalent: "")
        let wallMenu = NSMenu()
        let choose = NSMenuItem(title: "Choose Wallpaper…", action: #selector(chooseWallpaper), keyEquivalent: "")
        choose.target = self
        wallMenu.addItem(choose)
        let own = NSMenuItem(title: "Upload My Own Wallpaper…", action: #selector(addOwnWallpaper), keyEquivalent: "")
        own.target = self
        wallMenu.addItem(own)
        wallMenu.addItem(.separator())
        let restore = NSMenuItem(title: "Restore My Original Wallpaper", action: #selector(restoreWallpaper), keyEquivalent: "")
        restore.target = self
        restore.isEnabled = WallpaperManager.shared.currentID != nil
        wallMenu.addItem(restore)
        wallItem.submenu = wallMenu
        wallItem.image = icon("photo.fill")
        menu.addItem(wallItem)

        // Decorations
        let decoItem = NSMenuItem(title: "Decorations", action: nil, keyEquivalent: "")
        let decoMenu = NSMenu()
        let store = DecorationStore.shared
        // Every decoration, grouped. Hovering over one opens a side panel with all its choices
        // as pictures and an Add to Desktop button, all inside the menu.
        let panelHeight = min(640, (NSScreen.main?.visibleFrame.height ?? 900) - 140)
        for group in DecorationKind.Group.allCases {
            let header = NSMenuItem(title: group.rawValue.uppercased(), action: nil, keyEquivalent: "")
            header.isEnabled = false
            decoMenu.addItem(header)
            for kind in DecorationKind.allCases where kind.group == group {
                let unlocked = store.isUnlocked(kind)
                let item = NSMenuItem(title: unlocked ? kind.title : "\(kind.title) (catch gifts to unlock)", action: nil, keyEquivalent: "")
                let thumb = DecorationThumbnails.image(kind: kind, options: [:])
                let k = 22 / max(thumb.size.width, thumb.size.height)
                let icon = NSImage(size: NSSize(width: 24, height: 24), flipped: false) { rect in
                    let s = NSSize(width: thumb.size.width * k, height: thumb.size.height * k)
                    thumb.draw(in: NSRect(x: rect.midX - s.width / 2, y: rect.midY - s.height / 2, width: s.width, height: s.height))
                    return true
                }
                item.image = icon
                item.indentationLevel = 1
                if unlocked {
                    let panel = DecorationOptionsMenuView(kind: kind, maxHeight: panelHeight)
                    panel.onAdd = { d in
                        DecorationStore.shared.place(d)
                    }
                    let panelItem = NSMenuItem()
                    panelItem.view = panel
                    let sub = NSMenu()
                    sub.addItem(panelItem)
                    item.submenu = sub
                } else {
                    item.isEnabled = false
                }
                decoMenu.addItem(item)
            }
        }
        decoMenu.addItem(.separator())
        let hide = NSMenuItem(title: "Hide Decorations", action: #selector(toggleDecorations), keyEquivalent: "")
        hide.target = self
        hide.state = store.isHidden ? .on : .off
        decoMenu.addItem(hide)
        let removeAll = NSMenuItem(title: "Remove All Decorations…", action: #selector(removeAllDecorations), keyEquivalent: "")
        removeAll.target = self
        removeAll.isEnabled = !store.items.isEmpty
        decoMenu.addItem(removeAll)
        decoItem.submenu = decoMenu
        decoItem.image = icon("gift.fill")
        menu.addItem(decoItem)

        // Rain amount and mist
        func levels(_ title: String, _ symbol: String, _ choices: [(String, String, Bool)], _ action: Selector) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: ""), sub = NSMenu()
            for (name, value, on) in choices {
                let i = NSMenuItem(title: name, action: action, keyEquivalent: "")
                i.target = self; i.representedObject = value; i.state = on ? .on : .off
                sub.addItem(i)
            }
            item.image = icon(symbol); item.submenu = sub
            return item
        }
        func option(_ title: String, _ symbol: String, _ action: Selector, on: Bool? = nil, enabled: Bool = true) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self; item.image = icon(symbol); item.isEnabled = enabled
            if let on { item.state = on ? .on : .off }
            return item
        }
        monsoon.addItem(levels("Rain Amount", "cloud.heavyrain.fill", RainAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.rainAmount) }, #selector(pickRain(_:))))
        monsoon.addItem(levels("Mist", "cloud.fog.fill", FogAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.mistAmount) }, #selector(pickMist(_:))))
        monsoon.addItem(option("Shake Water Off Windows", "drop.fill", #selector(clearSnow), enabled: !settings.isPaused))
        if !DockInfo.canMeasureExactly { monsoon.addItem(option("Fit Dock Rain Exactly…", "dock.rectangle", #selector(fitDockSnow))) }
        monsoon.addItem(option("Lightning", "cloud.bolt.fill", #selector(toggleLightning), on: settings.lightningOn))
        monsoon.addItem(option("Rainy Visitors (frogs, ducks, paper boats, peacock)", "tortoise.fill", #selector(toggleRainVisitors), on: settings.rainVisitorsOn))
        monsoon.addItem(option("Rainbow", "rainbow", #selector(toggleRainbow), on: settings.rainbowOn))

        // Autumn
        autumn.addItem(levels("Falling Leaves", "leaf.fill", FogAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.leaves) }, #selector(pickLeaves(_:))))
        autumn.addItem(levels("Morning Mist", "cloud.fog.fill", FogAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.autumnMist) }, #selector(pickAutumnMist(_:))))
        autumn.addItem(option("Blow Leaves Off Windows", "arrow.up.right", #selector(clearSnow), enabled: !settings.isPaused))
        if !DockInfo.canMeasureExactly { autumn.addItem(option("Fit Dock Leaves Exactly…", "dock.rectangle", #selector(fitDockSnow))) }
        autumn.addItem(option("Gusts of Wind", "wind", #selector(toggleGusts), on: settings.gustsOn))
        autumn.addItem(option("Maple Branches", "tree.fill", #selector(toggleMaple), on: settings.mapleOn))
        autumn.addItem(option("Autumn Visitors (squirrel, foxes, owl, mouse)", "pawprint.fill", #selector(toggleAutumnVisitors), on: settings.autumnVisitorsOn))
        autumn.addItem(option("Harvest Moon and Geese", "moon.stars.fill", #selector(toggleMoon), on: settings.moonOn))

        // Spring
        spring.addItem(levels("Cherry Blossom", "leaf.fill", FogAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.petals) }, #selector(pickPetals(_:))))
        spring.addItem(levels("Butterflies", "sparkles", FogAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.butterflies) }, #selector(pickButterflies(_:))))
        spring.addItem(option("Shake Petals Off Windows", "wind", #selector(clearSnow), enabled: !settings.isPaused))
        if !DockInfo.canMeasureExactly { spring.addItem(option("Fit Dock Flowers Exactly…", "dock.rectangle", #selector(fitDockSnow))) }
        spring.addItem(option("Blossom Branches", "tree.fill", #selector(toggleBranches), on: settings.branchesOn))
        spring.addItem(option("Spring Visitors (chicks, lamb, hedgehog, snail)", "bird.fill", #selector(toggleSpringVisitors), on: settings.springVisitorsOn))
        spring.addItem(option("Hot-Air Balloons", "balloon.fill", #selector(toggleBalloons), on: settings.balloonsOn))

        // Summer
        summer.addItem(levels("Sunshine", "sun.max.fill", FogAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.sunshine) }, #selector(pickSunshine(_:))))
        summer.addItem(levels("Bubbles", "bubbles.and.sparkles.fill", FogAmount.allCases.map { ($0.title, $0.rawValue, $0 == settings.bubbles) }, #selector(pickBubbles(_:))))
        summer.addItem(option("Brush Sand Off Windows", "wind", #selector(clearSnow), enabled: !settings.isPaused))
        if !DockInfo.canMeasureExactly { summer.addItem(option("Fit Dock Sand Exactly…", "dock.rectangle", #selector(fitDockSnow))) }
        summer.addItem(option("Sea Waves", "water.waves", #selector(toggleWaves), on: settings.wavesOn))
        summer.addItem(option("Beach Visitors (crabs, turtles, flamingo, ice cream)", "fish.fill", #selector(toggleBeachVisitors), on: settings.beachVisitorsOn))
        summer.addItem(option("Sunset and Fireflies", "sunset.fill", #selector(toggleSunset), on: settings.sunsetOn))

        // Snow amount
        let amountItem = NSMenuItem(title: "Snow Amount", action: nil, keyEquivalent: "")
        let amountMenu = NSMenu()
        for amount in SnowAmount.allCases {
            let item = NSMenuItem(title: amount.title, action: #selector(pickAmount(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = amount.rawValue
            item.state = settings.snowAmount == amount ? .on : .off
            amountMenu.addItem(item)
        }
        amountItem.submenu = amountMenu
        amountItem.image = icon("cloud.snow.fill")
        winter.addItem(amountItem)

        // Fog
        let fogItem = NSMenuItem(title: "Fog", action: nil, keyEquivalent: "")
        let fogMenu = NSMenu()
        for amount in FogAmount.allCases {
            let item = NSMenuItem(title: amount.title, action: #selector(pickFog(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = amount.rawValue
            item.state = settings.fogAmount == amount ? .on : .off
            fogMenu.addItem(item)
        }
        fogItem.submenu = fogMenu
        fogItem.image = icon("cloud.fog.fill")
        winter.addItem(fogItem)

        let clear = NSMenuItem(title: "Brush Snow Off Windows", action: #selector(clearSnow), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = !settings.isPaused
        clear.image = icon("wind")
        winter.addItem(clear)

        // Snow lines up with the Dock's edges exactly once Nook may read the Dock's size.
        if !DockInfo.canMeasureExactly {
            let fit = NSMenuItem(title: "Fit Dock Snow Exactly…", action: #selector(fitDockSnow), keyEquivalent: "")
            fit.target = self
            fit.toolTip = "Lets Nook read the Dock's exact width (Accessibility permission), so snow covers the whole Dock."
            fit.image = icon("dock.rectangle")
            winter.addItem(fit)
        }

        let visitors = NSMenuItem(title: "Winter Visitors (reindeer, bunnies, snow clearers)", action: #selector(toggleVisitors), keyEquivalent: "")
        visitors.target = self
        visitors.state = settings.visitorsOn ? .on : .off
        visitors.image = icon("hare.fill")
        winter.addItem(visitors)

        // All January: watch the New Year fireworks again.
        if NewYearCelebration.shared.isNewYearSeason {
            let fireworks = NSMenuItem(title: "Replay New Year Fireworks", action: #selector(replayFireworks), keyEquivalent: "")
            fireworks.target = self
            fireworks.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)
            winter.addItem(fireworks)
        }

        // Pausing stops whichever weather is on.
        var pauses: [SeasonChoice: NSMenuItem] = [:]
        let lists: [SeasonChoice: NSMenu] = [.winter: winter, .spring: spring, .summer: summer, .monsoon: monsoon, .autumn: autumn]
        for (season, list) in lists {
            let pause = option("", "", #selector(togglePause))
            pauses[season] = pause
            list.addItem(pause)
        }

        menu.addItem(.separator())

        // The seasons, each with its options folded away underneath.
        seasons = [:]
        for season in SeasonChoice.allCases {
            guard let pause = pauses[season], let list = lists[season] else { continue }
            let item = NSMenuItem(title: season.title, action: nil, keyEquivalent: "")
            item.image = NSImage(systemSymbolName: season.symbol, accessibilityDescription: nil)
            item.action = #selector(seasonHeader(_:))
            item.target = self
            item.representedObject = season.rawValue
            let row = SeasonRowView(title: season.title, symbol: season.symbol)
            row.onClick = { [weak self] in self?.clickSeason(season) }
            item.view = row
            menu.addItem(item)
            let drawer = list.items
            for option in drawer {
                list.removeItem(option)
                option.indentationLevel = 1
                menu.addItem(option)
            }
            seasons[season] = SeasonPart(row: row, item: item, drawer: drawer, pause: pause)
        }
        markSeasons()

        menu.addItem(.separator())
        let help = NSMenuItem(title: "Help", action: #selector(openHelp), keyEquivalent: "")
        help.target = self
        menu.addItem(help)
        let feedback = NSMenuItem(title: "Share Feedback", action: #selector(openFeedback), keyEquivalent: "")
        feedback.target = self
        menu.addItem(feedback)
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit Nook", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        // Keep the menu as wide as it is with a season open, so it doesn't jump sideways.
        menu.minimumWidth = menu.size.width
        for (season, part) in seasons {
            part.row.isOpen = season == openDrawerNext
            for i in part.drawer { i.isHidden = season != openDrawerNext }
        }
        openDrawerNext = nil
    }

    // MARK: The season drawers

    /// Ticks the season that's on, and says what Pause will stop.
    private func markSeasons() {
        let settings = Settings.shared
        for (season, part) in seasons {
            part.row.isOn = season == settings.season
            part.item.state = part.row.isOn ? .on : .off
            part.pause.title = (settings.isPaused ? "Resume " : "Pause ") + season.weather
            part.pause.image = NSImage(systemSymbolName: settings.isPaused ? "play.fill" : "pause.fill", accessibilityDescription: nil)
        }
    }

    /// Puts a season on the desktop. If the weather was paused it starts again, so you see what you picked.
    private func pick(_ season: SeasonChoice) {
        guard Settings.shared.season != season else { return }
        Settings.shared.season = season
        if Settings.shared.isPaused { Settings.shared.isPaused = false }
        Analytics.shared.send("Setting.season", ["season": season.rawValue])
        for part in seasons.values { part.drawer.forEach { $0.isEnabled = true } }
        markSeasons()
    }

    /// Clicking a season turns it on and slides its options out; clicking it again folds them away.
    private func clickSeason(_ season: SeasonChoice) {
        let isNew = Settings.shared.season != season
        pick(season)
        for (s, part) in seasons { part.row.isOpen = s == season && (isNew || !part.row.isOpen) }
        drawerTimer?.invalidate()
        let timer = Timer(timeInterval: 0.025, repeats: true) { [weak self] timer in
            var moved = false
            for part in self?.seasons.values.map({ $0 }) ?? [] {
                let open = part.row.isOpen
                if let next = open ? part.drawer.first(where: { $0.isHidden }) : part.drawer.last(where: { !$0.isHidden }) {
                    next.isHidden = !open
                    moved = true
                }
            }
            if !moved { timer.invalidate() }
        }
        drawerTimer = timer
        RunLoop.main.add(timer, forMode: .common)      // menus only run timers in the common modes
    }

    func menuDidClose(_ menu: NSMenu) { drawerTimer?.invalidate() }
    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        DispatchQueue.main.async { [weak self] in self?.seasons.values.forEach { $0.row.needsDisplay = true } }
    }

    /// Grey, non-clickable lines that show a mode's score and controls.
    private func addInfo(_ lines: [String], to menu: NSMenu) {
        for line in lines {
            let info = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            info.isEnabled = false
            info.indentationLevel = 1
            menu.addItem(info)
        }
    }

    @objc private func pickMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = AppMode(rawValue: raw) else { return }
        Settings.shared.mode = mode
        if mode != .cozy {
            Analytics.shared.send("Game.started", ["game": mode.rawValue])
            Analytics.shared.reachedAha(via: "game")
        }
    }

    /// Pressing Return on the season's row closes the menu, so open it again with the drawer out.
    @objc private func seasonHeader(_ sender: NSMenuItem) {
        guard let season = SeasonChoice(rawValue: sender.representedObject as? String ?? "") else { return }
        openDrawerNext = seasons[season]?.row.isOpen == true ? nil : season
        pick(season)
        DispatchQueue.main.async { [weak self] in self?.showMenu() }
    }

    @objc private func pickRain(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = RainAmount(rawValue: raw) else { return }
        Settings.shared.rainAmount = amount
        Analytics.shared.send("Setting.rainAmount", ["level": amount.rawValue])
    }

    @objc private func pickMist(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.mistAmount = amount
        Analytics.shared.send("Setting.mist", ["level": amount.rawValue])
    }

    @objc private func toggleLightning() {
        Settings.shared.lightningOn.toggle()
        Analytics.shared.send("Setting.lightning", ["on": Settings.shared.lightningOn ? "true" : "false"])
    }

    @objc private func toggleRainVisitors() {
        Settings.shared.rainVisitorsOn.toggle()
        Analytics.shared.send("Setting.rainVisitors", ["on": Settings.shared.rainVisitorsOn ? "true" : "false"])
    }

    @objc private func toggleRainbow() {
        Settings.shared.rainbowOn.toggle()
        Analytics.shared.send("Setting.rainbow", ["on": Settings.shared.rainbowOn ? "true" : "false"])
    }

    @objc private func pickLeaves(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.leaves = amount
        Analytics.shared.send("Setting.leaves", ["level": amount.rawValue])
    }

    @objc private func pickAutumnMist(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.autumnMist = amount
        Analytics.shared.send("Setting.autumnMist", ["level": amount.rawValue])
    }

    @objc private func toggleGusts() {
        Settings.shared.gustsOn.toggle()
        Analytics.shared.send("Setting.gusts", ["on": Settings.shared.gustsOn ? "true" : "false"])
    }

    @objc private func toggleMaple() {
        Settings.shared.mapleOn.toggle()
        Analytics.shared.send("Setting.maple", ["on": Settings.shared.mapleOn ? "true" : "false"])
    }

    @objc private func toggleAutumnVisitors() {
        Settings.shared.autumnVisitorsOn.toggle()
        Analytics.shared.send("Setting.autumnVisitors", ["on": Settings.shared.autumnVisitorsOn ? "true" : "false"])
    }

    @objc private func toggleMoon() {
        Settings.shared.moonOn.toggle()
        Analytics.shared.send("Setting.moon", ["on": Settings.shared.moonOn ? "true" : "false"])
    }

    @objc private func pickPetals(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.petals = amount
        Analytics.shared.send("Setting.petals", ["level": amount.rawValue])
    }

    @objc private func pickButterflies(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.butterflies = amount
        Analytics.shared.send("Setting.butterflies", ["level": amount.rawValue])
    }

    @objc private func toggleBranches() {
        Settings.shared.branchesOn.toggle()
        Analytics.shared.send("Setting.branches", ["on": Settings.shared.branchesOn ? "true" : "false"])
    }

    @objc private func toggleSpringVisitors() {
        Settings.shared.springVisitorsOn.toggle()
        Analytics.shared.send("Setting.springVisitors", ["on": Settings.shared.springVisitorsOn ? "true" : "false"])
    }

    @objc private func toggleBalloons() {
        Settings.shared.balloonsOn.toggle()
        Analytics.shared.send("Setting.balloons", ["on": Settings.shared.balloonsOn ? "true" : "false"])
    }

    @objc private func pickSunshine(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.sunshine = amount
        Analytics.shared.send("Setting.sunshine", ["level": amount.rawValue])
    }

    @objc private func pickBubbles(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.bubbles = amount
        Analytics.shared.send("Setting.bubbles", ["level": amount.rawValue])
    }

    @objc private func toggleWaves() {
        Settings.shared.wavesOn.toggle()
        Analytics.shared.send("Setting.waves", ["on": Settings.shared.wavesOn ? "true" : "false"])
    }

    @objc private func toggleBeachVisitors() {
        Settings.shared.beachVisitorsOn.toggle()
        Analytics.shared.send("Setting.beachVisitors", ["on": Settings.shared.beachVisitorsOn ? "true" : "false"])
    }

    @objc private func toggleSunset() {
        Settings.shared.sunsetOn.toggle()
        Analytics.shared.send("Setting.sunset", ["on": Settings.shared.sunsetOn ? "true" : "false"])
    }

    @objc private func pickFog(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = FogAmount(rawValue: raw) else { return }
        Settings.shared.fogAmount = amount
        Analytics.shared.send("Setting.fog", ["level": amount.rawValue])
    }

    @objc private func pickAmount(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let amount = SnowAmount(rawValue: raw) else { return }
        Settings.shared.snowAmount = amount
        Analytics.shared.send("Setting.snowAmount", ["level": amount.rawValue])
    }

    @objc private func toggleDecorations() { DecorationStore.shared.isHidden.toggle() }

    @objc private func removeAllDecorations() {
        let alert = NSAlert()
        alert.messageText = "Remove every decoration?"
        alert.informativeText = "This takes all \(DecorationStore.shared.items.count) decorations off your desktop. It can't be undone."
        alert.addButton(withTitle: "Remove All")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { DecorationStore.shared.removeAll() }
    }

    @objc private func chooseWallpaper() { WallpaperPickerController.shared.show() }

    @objc private func addOwnWallpaper() { WallpaperPickerController.shared.showAndAddOwn() }

    @objc private func restoreWallpaper() { WallpaperManager.shared.restoreOriginal() }

    @objc private func clearSnow() { overlay.brushAllSnowOff() }
    @objc private func toggleGamePause() { Settings.shared.gamePaused.toggle() }

    /// Ends the game now and shows your scores, just like running out of lives.
    @objc private func endGame() {
        let mode = Settings.shared.mode
        let summary = mode == .catchGift ? GiftStats.shared.endGame()?.summary
            : (mode == .snowballFight ? SnowballStats.shared.endGame()?.summary : nil)
        Settings.shared.mode = .cozy
        if let summary { GameOverController.shared.show(summary) }
    }

    @objc private func openSkiRun() {
        SkiRunController.shared.show()
        Analytics.shared.send("Game.started", ["game": "skiRun"])
        Analytics.shared.reachedAha(via: "game")
    }
    @objc private func openPhotoBooth() { PhotoBoothController.shared.show() }
    @objc private func openPhotoAlbum() { PhotoBoothController.shared.showAlbum() }
    @objc private func toggleSkiPause() { SkiRunController.shared.togglePause() }
    @objc private func endSkiRun() { SkiRunController.shared.endRun() }

    @objc private func fitDockSnow() {
        let alert = NSAlert()
        let weather = Settings.shared.season.settles.lowercased()
        alert.messageText = "Fit \(weather) to the Dock exactly"
        alert.informativeText = "macOS only tells apps the Dock's exact width if you allow it. Nook uses this only to measure the Dock, nothing else.\n\nClick Continue, then turn on Nook in System Settings → Privacy & Security → Accessibility. The \(weather) will line up with the Dock shortly after."
        alert.addButton(withTitle: "Continue")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        DockInfo.askToMeasureExactly()
    }

    @objc private func toggleVisitors() {
        Settings.shared.visitorsOn.toggle()
        Analytics.shared.send("Setting.visitors", ["on": Settings.shared.visitorsOn ? "true" : "false"])
    }

    @objc private func replayFireworks() { NewYearCelebration.shared.play(trigger: "menu") }


    @objc private func togglePause() { Settings.shared.isPaused.toggle() }

    @objc private func openHelp() { Links.openHelp() }
    @objc private func openFeedback() { Links.openFeedback() }


    /// Before quitting, tell people how to get Nook back (until they tick "Don't show this again").
    @objc private func quit() {
        let key = "quitTipHidden"
        if !UserDefaults.standard.bool(forKey: key) {
            let alert = NSAlert()
            alert.messageText = "Quit Nook?"
            alert.informativeText = "The weather, visitors and games will stop. Your wallpaper and decorations are kept.\n\nTo bring Nook back, press Command-Space and type Nook, or open it from Launchpad or your Applications folder."
                + (LoginItem.isOn ? " It will also start by itself next time you log in." : "")
            alert.addButton(withTitle: "Quit Nook")
            alert.addButton(withTitle: "Cancel")
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = "Don't show this again"
            NSApp.activate(ignoringOtherApps: true)
            let answer = alert.runModal()
            if alert.suppressionButton?.state == .on { UserDefaults.standard.set(true, forKey: key) }
            guard answer == .alertFirstButtonReturn else { return }
        }
        NSApp.terminate(nil)
    }
}

/// A season's row. A normal menu item closes the menu when clicked; this one stays and opens its drawer.
private final class SeasonRowView: NSView {
    var onClick: () -> Void = {}
    var isOn = false { didSet { needsDisplay = true } }
    var isOpen = false {
        didSet { needsDisplay = true; setAccessibilityExpanded(isOpen) }
    }
    private let title: String, symbol: String

    init(title: String, symbol: String) {
        self.title = title; self.symbol = symbol
        super.init(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        autoresizingMask = .width
        setAccessibilityElement(true)
        setAccessibilityRole(.disclosureTriangle)
        setAccessibilityLabel(title)
    }
    required init?(coder: NSCoder) { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
    }
    override func mouseEntered(with event: NSEvent) { needsDisplay = true }
    override func mouseExited(with event: NSEvent) { needsDisplay = true }
    override func mouseUp(with event: NSEvent) { if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick() } }
    override func accessibilityPerformPress() -> Bool { onClick(); return true }

    override func draw(_ dirtyRect: NSRect) {
        let lit = enclosingMenuItem?.isHighlighted ?? false
        if lit {
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 4, yRadius: 4).fill()
        }
        let ink: NSColor = lit ? .white : .textColor
        func symbol(_ name: String, _ size: CGFloat, _ weight: NSFont.Weight, at x: CGFloat) {
            let style = NSImage.SymbolConfiguration(pointSize: size, weight: weight).applying(.init(paletteColors: [ink]))
            guard let i = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(style) else { return }
            i.draw(in: NSRect(x: x - i.size.width / 2, y: bounds.midY - i.size.height / 2, width: i.size.width, height: i.size.height))
        }
        if isOn { symbol("checkmark", 10, .bold, at: 14) }
        symbol(self.symbol, 13, .regular, at: 35.5)
        symbol(isOpen ? "chevron.down" : "chevron.right", 10, .bold, at: bounds.maxX - 19)
        let text = NSAttributedString(string: title, attributes: [.font: NSFont.menuFont(ofSize: 0).withWeight(.semibold), .foregroundColor: ink])
        text.draw(at: NSPoint(x: 53, y: bounds.midY - text.size().height / 2))
    }
}

private extension NSFont {
    func withWeight(_ weight: NSFont.Weight) -> NSFont {
        NSFont.systemFont(ofSize: pointSize, weight: weight)
    }
}
