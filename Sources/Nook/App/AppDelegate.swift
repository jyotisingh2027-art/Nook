import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var overlay: OverlayController!
    private var statusMenu: StatusMenuController!

    /// Opening Nook again (from Spotlight, Launchpad or Applications) while it's already running
    /// opens its menu in the top bar, since Nook has no window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusMenu?.showMenu()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        Analytics.shared.stop()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        PowerMonitor.shared.start()
        Analytics.shared.start()
        WallpaperManager.shared.start()
        overlay = OverlayController(season: Settings.shared.season.make())
        overlay.start()
        NewYearCelebration.shared.start()
        LoginItem.turnOnFirstTime()
        // The very first time, open the menu so new people see where Nook lives.
        if !UserDefaults.standard.bool(forKey: "menuShownOnce") {
            UserDefaults.standard.set(true, forKey: "menuShownOnce")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.statusMenu?.showMenu() }
        }
        statusMenu = StatusMenuController(overlay: overlay)
        watchDeleteKey()
    }

    /// Pressing Delete (or Fn-Delete) removes the selected decoration, unless you're typing in a field.
    private func watchDeleteKey() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let deleteKeys: Set<UInt16> = [51, 117]
            // In the Photo Booth, Delete removes the selected sticker instead.
            if deleteKeys.contains(event.keyCode), let booth = PhotoBoothController.shared.window,
               NSApp.keyWindow === booth, !(booth.firstResponder is NSText) {
                return PhotoBoothController.shared.deleteSelected() ? nil : event
            }
            guard deleteKeys.contains(event.keyCode),
                  let id = DecorationStore.shared.selectedID,
                  !(NSApp.keyWindow?.firstResponder is NSText) else { return event }
            DecorationStore.shared.remove(id)
            // Hand the keyboard back to the app you were using.
            if let overlay = NSApp.keyWindow as? OverlayWindow { overlay.resignKey() }
            return nil
        }
    }
}
