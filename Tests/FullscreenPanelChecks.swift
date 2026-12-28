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
        checkHoverTransitions(on: region)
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
        checkTrackpadOwnership()
        checkSharingFinishes()
        print("PASS: actual NSPanel visibility, hit regions, hover transitions, trackpad ownership and sharing release")
    }

    @MainActor private static func checkHoverTransitions(on region: KiyiHitRegionView) {
        var changes: [KiyiPointerPresence] = []
        region.onHoverChange = { changes.append($0) }
        defer { region.onHoverChange = { _ in } }
        region.updatePointerInside(true, pointerMoved: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        precondition(changes == [.inside], "Layout changes under the pointer must not trigger hover opening")
        region.updatePointerInside(true, pointerMoved: true)
        region.updatePointerInside(true, pointerMoved: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        precondition(changes == [.inside, .entered], "Actual movement must trigger hover once")
        region.updatePointerInside(false, pointerMoved: true)
        region.updatePointerInside(true, pointerMoved: true)
        region.updatePointerInside(false, pointerMoved: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        precondition(changes == [.inside, .entered, .outside], "Ignore stale hover callbacks")
    }

    private static func checkTrackpadOwnership() {
        var header = KiyiTrackpadSequence()
        precondition(header.delta(axis: .vertical, phase: .began, beganInside: false, horizontal: 0, vertical: -10) == nil)
        precondition(header.delta(axis: .vertical, phase: .changed, beganInside: true, horizontal: 0, vertical: -200) == nil)
        precondition(header.delta(axis: .vertical, phase: .began, beganInside: true, horizontal: 10, vertical: -1) == nil)
        precondition(header.delta(axis: .vertical, phase: .changed, beganInside: true, horizontal: 0, vertical: -200) == nil)
        precondition(header.delta(axis: .vertical, phase: .began, beganInside: true, horizontal: 1, vertical: -10) == -10)
        precondition(header.delta(axis: .vertical, phase: .cancelled, beganInside: true, horizontal: 1, vertical: -10) == nil)
        precondition(header.delta(axis: .vertical, phase: .changed, beganInside: true, horizontal: 0, vertical: -200) == nil)

        var slider = KiyiTrackpadSequence()
        precondition(slider.delta(axis: .horizontal, phase: .began, beganInside: true, horizontal: 1, vertical: 10) == nil)
        precondition(slider.delta(axis: .horizontal, phase: .changed, beganInside: true, horizontal: 16, vertical: 1) == nil)
        precondition(slider.delta(axis: .horizontal, phase: .began, beganInside: true, horizontal: 16, vertical: 1) == 16)
        precondition(slider.delta(axis: .horizontal, phase: .changed, beganInside: false, horizontal: 10, vertical: 1) == 10)
        precondition(slider.delta(axis: .horizontal, phase: .ended, beganInside: false, horizontal: 0, vertical: 0) == nil)
        precondition(slider.delta(axis: .horizontal, phase: .changed, beganInside: true, horizontal: 10, vertical: 1) == nil)
    }

    @MainActor private static func checkSharingFinishes() {
        let sharing = SharingStateManager.shared
        let lifecycle = sharing.makeDelegate()
        let service = NSSharingService(title: "Panel check", image: NSImage(), alternateImage: nil) {}
        lifecycle.markPickerBegan()
        precondition(sharing.preventNotchClose)
        lifecycle.markServiceBegan()
        lifecycle.sharingService(service, willShareItems: [])
        lifecycle.sharingService(service, didShareItems: [])
        precondition(!sharing.preventNotchClose, "The picker and its service must release a single session")
    }
}
