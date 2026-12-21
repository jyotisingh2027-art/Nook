import AppKit

/// A transparent, borderless window covering one screen. It sits just above the Dock
/// so snow can settle on it, and lets every click pass straight through.
final class OverlayWindow: NSPanel {
    init(screen: NSScreen) {
        // A non-activating panel: grabbing a decoration never steals focus from the app you're using.
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true   // clicks go through to your apps
        acceptsMouseMovedEvents = true
        isFloatingPanel = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    /// Set while a decoration is selected, so the Delete key reaches Nook. Because this is a
    /// non-activating panel, the app you were using stays in front.
    var acceptsKeys = false

    override var canBecomeKey: Bool { acceptsKeys }

    /// Clicking anywhere else lets go of the selected decoration, so its outline disappears.
    override func resignKey() {
        super.resignKey()
        if acceptsKeys {
            acceptsKeys = false
            DecorationStore.shared.selectedID = nil
        }
    }
    override var canBecomeMain: Bool { false }

    /// Keys other than Delete and Esc (handled by the app) are ignored quietly, without a beep.
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 51 || event.keyCode == 117, let id = DecorationStore.shared.selectedID {
            DecorationStore.shared.remove(id)  // Delete, in case the app-wide watcher missed it
            DecorationStore.shared.selectedID = nil
            resignKey()
        } else if event.keyCode == 53 {      // Esc: let go of the selected decoration
            DecorationStore.shared.selectedID = nil
            resignKey()
        }
    }
}
