import AppKit
import ServiceManagement

/// "Open at Login": Nook starts by itself when the Mac starts, so quitting it is never for good.
enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Nook: couldn't change Open at Login: \(error)")
        }
        Analytics.shared.send("Setting.openAtLogin", ["on": isOn ? "true" : "false"])
    }

    /// Turned on once, the first time Nook runs from Applications. People can switch it off in the menu.
    static func turnOnFirstTime() {
        let key = "loginItemOfferedOnce"
        guard !UserDefaults.standard.bool(forKey: key),
              Bundle.main.bundlePath.hasPrefix("/Applications") else { return }
        UserDefaults.standard.set(true, forKey: key)
        if !isOn { set(true) }
    }
}
