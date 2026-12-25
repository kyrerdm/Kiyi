import AppKit
import ScreenSaver
@main struct SaverBundleChecks {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let bundle=Bundle(path:CommandLine.arguments[1])!
        try bundle.loadAndReturnError()
        guard let principal=bundle.principalClass as? NSObject.Type else {fatalError("Missing principal class")}
        precondition(principal.isSubclass(of:ScreenSaverView.self))
        precondition(NSStringFromClass(principal)=="KiyiMatrisScreenSaverView")
        print("PASS: packaged .saver loads its real ScreenSaverView principal class")
    }
}
