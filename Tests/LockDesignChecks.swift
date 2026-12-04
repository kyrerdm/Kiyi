import AppKit
import SwiftUI
@main struct LockDesignChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        var count = 0
        for style in ["glass", "simple", "digital"] {
            for language in ["tr", "en", "de"] {
                for seconds in [false, true] {
                    let view = KiyiLockClockFace(date: Date(timeIntervalSince1970: 1780758240), style: style,
                                                 size: 140, tint: .cyan.opacity(0.8), locale: Locale(identifier: language), seconds: seconds)
                        .frame(width: 800, height: 240).background(.black).environment(\.colorScheme, .dark)
                    let window = NSWindow(contentRect: CGRect(x: -10000, y: -10000, width: 800, height: 240), styleMask: [.borderless], backing: .buffered, defer: false)
                    window.isReleasedWhenClosed = false
                    precondition(window.contentView != nil)
                    let installed = kiyiInstallLockContent(view, in: window)
                    precondition(window.contentView === installed)
                    precondition(kiyiInstallLockContent(view, in: window) === installed)
                    let host = installed
                    window.orderFrontRegardless(); host.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.03))
                    precondition(host.fittingSize.width <= 800 && host.fittingSize.height <= 240, "Clock overflow \(style) \(language)")
                    if language == "tr", !seconds, CommandLine.arguments.count > 1,
                       let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                        host.cacheDisplay(in: host.bounds, to: bitmap)
                        try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "-" + style + ".png"))
                    }
                    window.close(); count += 1
                }
            }
        }
        print("PASS: \(count) clock renders across all styles, languages and seconds options")
    }
}
