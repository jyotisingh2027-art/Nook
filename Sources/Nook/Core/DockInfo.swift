import AppKit
import ApplicationServices

/// Finds where the Dock is. With Accessibility permission Nook reads the Dock's exact width
/// from macOS; without it, the width is estimated from the Dock's own settings, which can be
/// off when windows are minimised into the Dock or many apps are open.
enum DockInfo {
    /// True once you've let Nook read the Dock's size (System Settings → Privacy & Security → Accessibility).
    static var canMeasureExactly: Bool { AXIsProcessTrusted() }

    /// Shows the macOS prompt that leads to the Accessibility setting.
    static func askToMeasureExactly() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// The Dock's icon shelf, left edge and width, in AppKit global coordinates. Nil without permission.
    private static func measuredShelf() -> (minX: CGFloat, width: CGFloat)? {
        guard AXIsProcessTrusted(),
              let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return nil }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        var children: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXChildrenAttribute as CFString, &children) == .success,
              let items = children as? [AXUIElement] else { return nil }
        for item in items {
            var role: CFTypeRef?
            AXUIElementCopyAttributeValue(item, kAXRoleAttribute as CFString, &role)
            guard (role as? String) == (kAXListRole as String) else { continue }
            var posValue: CFTypeRef?, sizeValue: CFTypeRef?
            guard AXUIElementCopyAttributeValue(item, kAXPositionAttribute as CFString, &posValue) == .success,
                  AXUIElementCopyAttributeValue(item, kAXSizeAttribute as CFString, &sizeValue) == .success,
                  let pv = posValue, let sv = sizeValue,
                  CFGetTypeID(pv) == AXValueGetTypeID(), CFGetTypeID(sv) == AXValueGetTypeID() else { continue }
            var pos = CGPoint.zero, size = CGSize.zero
            AXValueGetValue(pv as! AXValue, .cgPoint, &pos)
            AXValueGetValue(sv as! AXValue, .cgSize, &size)
            // A bottom Dock is much wider than tall; skip anything else.
            guard size.width > 60, size.width > size.height else { continue }
            // Accessibility measures the icons; the frosted shelf reaches a little further each side.
            return (pos.x - 4, size.width + 8)
        }
        return nil
    }

    /// The Dock's shelf in AppKit global coordinates, or nil if hidden / not at the bottom.
    static func dockRect() -> CGRect? {
        let prefs = UserDefaults(suiteName: "com.apple.dock")
        if prefs?.bool(forKey: "autohide") == true { return nil }
        let orientation = prefs?.string(forKey: "orientation") ?? "bottom"
        guard orientation == "bottom" else { return nil }

        // The screen that has space reserved at the bottom is the one showing the Dock.
        guard let screen = NSScreen.screens.first(where: { $0.visibleFrame.minY - $0.frame.minY > 8 }) else { return nil }
        let inset = screen.visibleFrame.minY - screen.frame.minY

        let tile = CGFloat(prefs?.double(forKey: "tilesize") ?? 0).nonZero ?? 48
        let pinned = prefs?.array(forKey: "persistent-apps") as? [[String: Any]] ?? []
        let others = prefs?.array(forKey: "persistent-others")?.count ?? 0
        let showRecents = prefs?.object(forKey: "show-recents") as? Bool ?? true
        let recents = showRecents ? min(prefs?.array(forKey: "recent-apps")?.count ?? 0, 3) : 0

        let pinnedIDs = Set(pinned.compactMap { item -> String? in
            (item["tile-data"] as? [String: Any])?["bundle-identifier"] as? String
        })
        let runningUnpinned = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular
                && $0.bundleIdentifier != "com.apple.finder"
                && !pinnedIDs.contains($0.bundleIdentifier ?? "")
        }.count
        let extraApps = showRecents ? max(runningUnpinned, 0) : runningUnpinned
        let items = 1 + pinned.count + max(extraApps, recents) + others + 1   // Finder ... Trash
        let separators: CGFloat = (recents > 0 || runningUnpinned > 0) ? 2 : 1

        let slot = tile * 1.08
        var width = CGFloat(items) * slot + separators * tile * 0.45 + tile * 0.55
        width = min(width, screen.frame.width - 8)
        var minX = screen.frame.midX - width / 2
        // Use the real width when macOS lets us read it (it's the same height either way).
        if let shelf = measuredShelf(), shelf.minX >= screen.frame.minX - 2, shelf.minX + shelf.width <= screen.frame.maxX + 2 {
            minX = shelf.minX
            width = shelf.width
        }

        let top = screen.frame.minY + inset - 2
        let height = max(inset - 6, tile)
        return CGRect(x: minX, y: top - height, width: width, height: height)
    }
}

private extension CGFloat {
    var nonZero: CGFloat? { self > 0 ? self : nil }
}
