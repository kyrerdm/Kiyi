import AppKit

/// Suppress the whole panel: transparent SwiftUI content alone still catches clicks.
class KiyiFullscreenPanel: NSPanel {
    private let hitRegions = NSHashTable<KiyiHitRegionView>.weakObjects()
    private var usesHitRegions = false
    private var localPointerMonitor: Any?
    private var globalPointerMonitor: Any?
    private var pointerCaptured = false

    func requireHitRegion() {
        usesHitRegions = true
        refreshMouseAcceptance()
    }

    func addHitRegion(_ view: KiyiHitRegionView) {
        usesHitRegions = true
        hitRegions.add(view)
        installPointerMonitors()
        refreshMouseAcceptance()
    }

    func removeHitRegion(_ view: KiyiHitRegionView) {
        hitRegions.remove(view)
        refreshMouseAcceptance()
    }

    func acceptsPointer(at screenPoint: CGPoint) -> Bool {
        guard isVisible, !isFullscreenHidden else { return false }
        // Other panel users without a SwiftUI region keep their native behavior.
        guard usesHitRegions else { return true }
        let point = convertPoint(fromScreen: screenPoint)
        return hitRegions.allObjects.contains { $0.containsWindowPoint(point) }
    }

    func refreshMouseAcceptance(pointerMoved: Bool = false) {
        let available = isVisible && !isFullscreenHidden
        if !available || (pointerMoved && NSEvent.pressedMouseButtons == 0) {
            pointerCaptured = false
        }
        let point = convertPoint(fromScreen: NSEvent.mouseLocation)
        var acceptsMouse = !usesHitRegions || pointerCaptured
        for region in hitRegions.allObjects {
            let inside = available && (pointerCaptured || region.containsWindowPoint(point))
            region.updatePointerInside(inside, pointerMoved: pointerMoved && !pointerCaptured && NSEvent.pressedMouseButtons == 0)
            acceptsMouse = acceptsMouse || inside
        }
        let ignoresMouse = !available || !acceptsMouse
        if ignoresMouseEvents != ignoresMouse { ignoresMouseEvents = ignoresMouse }
    }

    private func installPointerMonitors() {
        guard localPointerMonitor == nil else { return }
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged,
                                          .otherMouseDragged, .leftMouseDown, .leftMouseUp]
        localPointerMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self else { return event }
            if event.type == .leftMouseDown, event.window === self,
               self.acceptsPointer(at: NSEvent.mouseLocation) {
                self.pointerCaptured = true
            }
            if event.type == .leftMouseUp { self.pointerCaptured = false }
            self.refreshMouseAcceptance(pointerMoved: event.type == .mouseMoved)
            return event
        }
        globalPointerMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self else { return }
            if event.type == .leftMouseUp { self.pointerCaptured = false }
            self.refreshMouseAcceptance(pointerMoved: event.type == .mouseMoved)
        }
    }

    deinit {
        if let localPointerMonitor { NSEvent.removeMonitor(localPointerMonitor) }
        if let globalPointerMonitor { NSEvent.removeMonitor(globalPointerMonitor) }
    }

    private var fullscreenSuppressed = false
    private var restoreAfterFullscreen = false
    private var isFullscreenHidden: Bool { fullscreenSuppressed && !fullscreenExempt && !privacyPromptMode }
    var fullscreenExempt = false {
        didSet { applyFullscreenVisibility() }
    }
    var privacyPromptMode = false {
        didSet { applyFullscreenVisibility() }
    }

    func setFullscreenSuppressed(_ hidden: Bool) {
        guard fullscreenSuppressed != hidden else { return }
        fullscreenSuppressed = hidden
        applyFullscreenVisibility()
    }

    private func applyFullscreenVisibility() {
        if isFullscreenHidden {
            if isVisible { restoreAfterFullscreen = true }
            pointerCaptured = false
            ignoresMouseEvents = true
            super.orderOut(nil)
            refreshMouseAcceptance()
        } else {
            refreshMouseAcceptance()
            if restoreAfterFullscreen {
                restoreAfterFullscreen = false
                orderFrontRegardless()
            }
        }
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        super.setFrame(frameRect, display: flag)
        refreshMouseAcceptance()
    }

    override func orderFrontRegardless() {
        guard !isFullscreenHidden else { return }
        super.orderFrontRegardless()
        refreshMouseAcceptance()
    }

    override func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
        guard place == .out || !isFullscreenHidden else { return }
        super.order(place, relativeTo: otherWin)
        refreshMouseAcceptance()
    }
}
