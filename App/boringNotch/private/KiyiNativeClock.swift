import AppKit
import Combine

/// Observes the system clock's appearance setting. Kıyı never writes loginwindow
/// preferences or changes authentication; the user chooses visibility in macOS.
@MainActor final class KiyiNativeClock: ObservableObject {
    static let shared = KiyiNativeClock()
    @Published private(set) var nativeClockVisible = true
    private var timer: Timer?
    var available: Bool { !nativeClockVisible }

    init() { refresh() }

    nonisolated static func isVisible(in data: Data?) -> Bool {
        guard let data, let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let value = dict["UsesLargeDateTime"] as? NSNumber else { return true }
        return value.boolValue
    }

    func refresh() {
        let data = try? Data(contentsOf: URL(fileURLWithPath: "/Library/Preferences/com.apple.loginwindow.plist"))
        let visible = Self.isVisible(in: data)
        if nativeClockVisible != visible { nativeClockVisible = visible }
    }

    @discardableResult func activate() -> Bool {
        refresh()
        if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
        }
        return available
    }

    func stopWatching() { timer?.invalidate(); timer = nil }

    func openSettings() {
        let pane: String
        if #available(macOS 27, *) { pane = "com.apple.Wallpaper-Settings.extension" }
        else { pane = "com.apple.Lock-Screen-Settings.extension" }
        if let url = URL(string: "x-apple.systempreferences:" + pane) { NSWorkspace.shared.open(url) }
    }
}
