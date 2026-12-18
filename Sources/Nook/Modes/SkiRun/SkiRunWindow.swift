import AppKit
import SpriteKit

/// Ski Run plays in its own window (it can go full screen), so your desktop stays usable.
final class SkiRunController: NSObject, NSWindowDelegate {
    static let shared = SkiRunController()

    private var window: NSWindow?
    private var view: SkiRunView?
    private let scene = SkiRunScene(size: CGSize(width: 1100, height: 720))

    func show() {
        if window == nil { build() }
        view?.isPaused = false
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        if let view { window?.makeFirstResponder(view) }
        // The very first time, explain how to play.
        GameIntro.skiRun.showIfFirstTime()
    }

    private func build() {
        let frame = NSRect(x: 0, y: 0, width: 1100, height: 720)
        let w = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: false)
        w.title = "Ski Run"
        w.isReleasedWhenClosed = false
        w.collectionBehavior.insert(.fullScreenPrimary)
        w.contentMinSize = NSSize(width: 720, height: 520)
        w.acceptsMouseMovedEvents = true
        w.delegate = self
        w.center()

        let v = SkiRunView(frame: frame)
        v.autoresizingMask = [.width, .height]
        v.ignoresSiblingOrder = true
        v.preferredFramesPerSecond = 60
        v.onKey = { [weak self] code, down, isRepeat in
            self?.scene.keyChanged(code, down: down, isRepeat: isRepeat)
        }
        scene.scaleMode = .resizeFill
        v.presentScene(scene)
        w.contentView = v

        window = w
        view = v
    }

    // MARK: For the menu

    var isInRun: Bool { scene.isInRun }
    var isRunPaused: Bool { scene.isRunPaused }

    func togglePause() {
        scene.togglePause()
        show()
    }

    func endRun() {
        scene.endRunNow()
        show()
    }

    // Pause when you switch to another app, and stop drawing while the window is closed.
    func windowDidResignKey(_ notification: Notification) { scene.pauseIfPlaying() }
    func windowDidMiniaturize(_ notification: Notification) { scene.pauseIfPlaying() }
    func windowWillClose(_ notification: Notification) {
        scene.pauseIfPlaying()
        view?.isPaused = true
    }
}

/// Passes key presses (arrows, Space, Esc) to the game.
final class SkiRunView: SKView {
    var onKey: ((UInt16, Bool, Bool) -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func keyDown(with event: NSEvent) { onKey?(event.keyCode, true, event.isARepeat) }
    override func keyUp(with event: NSEvent) { onKey?(event.keyCode, false, false) }
}
