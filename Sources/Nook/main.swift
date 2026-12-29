import AppKit

// Nook runs as a menu-bar-only app (no Dock icon).
if let i = CommandLine.arguments.firstIndex(of: "--render-decorations"), i + 1 < CommandLine.arguments.count {
    DecorationPreview.renderSheet(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-panel"), i + 2 < CommandLine.arguments.count {
    DecorationPreview.renderPanel(to: CommandLine.arguments[i + 1], page: CommandLine.arguments[i + 2])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-visitors"), i + 1 < CommandLine.arguments.count {
    VisitorArt.renderSheet(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-winter"), i + 1 < CommandLine.arguments.count {
    WinterPreview.render(to: CommandLine.arguments[i + 1])
    exit(0)
}

if CommandLine.arguments.contains("--test-wallpaper") {
    WallpaperManager.shared.selfTest()
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-imp"), i + 1 < CommandLine.arguments.count {
    FrostImpPreview.render(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-gameover"), i + 1 < CommandLine.arguments.count {
    GameOverController.renderPreview(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-move"), i + 1 < CommandLine.arguments.count {
    WinterPreview.renderMove(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-monsoon"), i + 1 < CommandLine.arguments.count {
    SeasonPreview.monsoon(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-summer"), i + 1 < CommandLine.arguments.count {
    SeasonPreview.summer(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-spring"), i + 1 < CommandLine.arguments.count {
    SeasonPreview.spring(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-autumn"), i + 1 < CommandLine.arguments.count {
    SeasonPreview.autumn(to: CommandLine.arguments[i + 1])
    exit(0)
}

if CommandLine.arguments.contains("--test-seasons") {
    SeasonPreview.testSwitching()
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-menu"), i + 1 < CommandLine.arguments.count {
    StatusMenuController.renderMenu(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--render-photobooth"), i + 1 < CommandLine.arguments.count {
    PhotoBoothPreview.render(to: CommandLine.arguments[i + 1])
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--test-photobooth"), i + 1 < CommandLine.arguments.count {
    PhotoBoothPreview.liveTest(CommandLine.arguments[i + 1])
    exit(0)
}

let app = NSApplication.shared
let appDelegate = AppDelegate()
app.delegate = appDelegate
app.setActivationPolicy(.accessory)
app.run()
