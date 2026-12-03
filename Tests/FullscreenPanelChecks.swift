import AppKit
import SwiftUI

@main
struct FullscreenPanelChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        let panel = KiyiFullscreenPanel(contentRect: CGRect(x: -10000, y: -10000, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.orderFrontRegardless()
        precondition(panel.isVisible)
        for _ in 0..<10 {
            panel.setFullscreenSuppressed(true)
            precondition(!panel.isVisible && panel.ignoresMouseEvents)
            panel.alphaValue = 1
            panel.orderFrontRegardless()
            panel.order(.above, relativeTo: 0)
            precondition(!panel.isVisible && panel.ignoresMouseEvents)
            panel.setFullscreenSuppressed(false)
            precondition(panel.isVisible && !panel.ignoresMouseEvents)
        }
        panel.orderOut(nil)
        panel.setFullscreenSuppressed(true)
        panel.setFullscreenSuppressed(false)
        precondition(!panel.isVisible, "An already hidden panel must stay hidden")
        panel.orderFrontRegardless()
        panel.setFullscreenSuppressed(true)
        panel.fullscreenExempt = true
        precondition(panel.isVisible && !panel.ignoresMouseEvents)
        panel.fullscreenExempt = false
        precondition(!panel.isVisible && panel.ignoresMouseEvents)
        panel.setFullscreenSuppressed(false)
        precondition(panel.isVisible)
        // Only the visible region can receive input, regardless of the hosting window size.
        let content = NSView(frame: CGRect(x: 0, y: 0, width: 680, height: 400))
        panel.contentView = content
        let region = KiyiHitRegionView(frame: CGRect(x: 240, y: 360, width: 200, height: 40))
        region.pathProvider = { CGPath(roundedRect: $0, cornerWidth: 12, cornerHeight: 12, transform: nil) }
        content.addSubview(region)
        func screenPoint(_ local: CGPoint) -> CGPoint {
            panel.convertPoint(toScreen: region.convert(local, to: nil))
        }
        precondition(panel.acceptsPointer(at: screenPoint(CGPoint(x: 100, y: 20))))
        precondition(!panel.acceptsPointer(at: screenPoint(CGPoint(x: -20, y: 20))))
        precondition(!panel.acceptsPointer(at: screenPoint(CGPoint(x: 100, y: 100))))
        precondition(!panel.acceptsPointer(at: screenPoint(CGPoint(x: 0, y: 0))), "Transparent corners must pass through")
        region.setFrameSize(CGSize(width: 440, height: 220))
        precondition(panel.acceptsPointer(at: screenPoint(CGPoint(x: 350, y: 120))))
        region.setFrameSize(CGSize(width: 200, height: 40))
        precondition(!panel.acceptsPointer(at: screenPoint(CGPoint(x: 350, y: 120))), "Closing must remove the old expanded hit area")
        panel.refreshMouseAcceptance()
        precondition(panel.ignoresMouseEvents, "The actual pointer is outside this offscreen test panel")
        panel.setFullscreenSuppressed(true)
        precondition(!panel.acceptsPointer(at: screenPoint(CGPoint(x: 100, y: 20))))
        panel.setFullscreenSuppressed(false)
        precondition(panel.acceptsPointer(at: screenPoint(CGPoint(x: 100, y: 20))))
        region.removeFromSuperview()
        precondition(!panel.acceptsPointer(at: panel.frame.origin), "A removed region must fail closed")
        // Verify SwiftUI background probes report the actual rendered layout, not
        // the full hosting window, including a live open/close size change.
        func root(width: CGFloat, height: CGFloat) -> some View {
            Rectangle().frame(width: width, height: height)
                .background(KiyiInteractionRegion(onHoverChange: { _ in }) {
                    CGPath(rect: $0, transform: nil)
                })
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        panel.setFrame(CGRect(x: -10000, y: -10000, width: 680, height: 400), display: false)
        let hosting = NSHostingView(rootView: root(width: 200, height: 40))
        panel.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        let topCenter = CGPoint(x: panel.frame.midX, y: panel.frame.maxY - 20)
        let belowCompact = CGPoint(x: panel.frame.midX, y: panel.frame.maxY - 120)
        precondition(panel.acceptsPointer(at: topCenter), "SwiftUI probe must register the visible island")
        panel.orderOut(nil)
        precondition(!panel.acceptsPointer(at: topCenter), "An ordered-out panel must not react to hover")
        panel.orderFrontRegardless()
        precondition(panel.acceptsPointer(at: topCenter))
        precondition(!panel.acceptsPointer(at: belowCompact))
        hosting.rootView = root(width: 400, height: 220)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        precondition(panel.acceptsPointer(at: belowCompact))
        hosting.rootView = root(width: 200, height: 40)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        precondition(!panel.acceptsPointer(at: belowCompact))
        panel.close()
        // Exercise the production CGWindow metadata path with a real borderless window.
        guard let screen = NSScreen.screens.first,
              let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            fatalError("A WindowServer display is required for runtime checks")
        }
        let display = CGDisplayBounds(number.uint32Value)
        let game = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        game.isReleasedWhenClosed = false
        game.isOpaque = false
        game.backgroundColor = .clear
        game.ignoresMouseEvents = true
        game.orderFrontRegardless()
        let pid = ProcessInfo.processInfo.processIdentifier
        // WindowServer commits geometry asynchronously. Wait for the expected
        // server state instead of assuming one rendering frame is enough.
        func expectCoverage(_ expected: Set<String>) {
            let deadline = Date().addingTimeInterval(2)
            repeat {
                if KiyiFullscreenWindows.coveredDisplays(pid: pid, displays: [("test", display)]) == expected { return }
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            } while Date() < deadline
            preconditionFailure("WindowServer coverage did not settle to \(expected)")
        }
        expectCoverage(["test"])
        game.setFrame(screen.visibleFrame.insetBy(dx: 40, dy: 40), display: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        expectCoverage([])
        game.close()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        expectCoverage([])
        print("PASS: actual NSPanel hiding, input pass-through, blocked reorder, restoration, lock-screen exemption and real borderless WindowServer detection, compact/open hit regions and transparent corners")
    }
}
