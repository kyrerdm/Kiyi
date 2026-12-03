import AppKit
import SwiftUI

/// A layout probe only; never a separate mouse or drag destination.
struct KiyiInteractionRegion: NSViewRepresentable {
    let path: (CGRect) -> CGPath
    let onHoverChange: (Bool) -> Void

    init(onHoverChange: @escaping (Bool) -> Void, path: @escaping (CGRect) -> CGPath) {
        self.path = path
        self.onHoverChange = onHoverChange
    }

    func makeNSView(context: Context) -> KiyiHitRegionView {
        let view = KiyiHitRegionView()
        view.pathProvider = path
        view.onHoverChange = onHoverChange
        return view
    }

    func updateNSView(_ view: KiyiHitRegionView, context: Context) {
        view.pathProvider = path
        view.onHoverChange = onHoverChange
        view.refreshPanel()
    }
}

class KiyiHitRegionView: NSView {
    var pathProvider: (CGRect) -> CGPath = { CGPath(rect: $0, transform: nil) }
    var onHoverChange: (Bool) -> Void = { _ in }
    private var pointerInside = false

    func updatePointerInside(_ inside: Bool) {
        guard pointerInside != inside else { return }
        pointerInside = inside
        // AppKit layout may be inside a SwiftUI update. Defer state mutations.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.pointerInside == inside else { return }
            self.onHoverChange(inside)
        }
    }

    private weak var registeredPanel: KiyiFullscreenPanel?
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        registeredPanel?.removeHitRegion(self)
        super.viewDidMoveToWindow()
        registeredPanel = window as? KiyiFullscreenPanel
        registeredPanel?.addHitRegion(self)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        refreshPanel()
    }

    override func setFrameOrigin(_ newOrigin: NSPoint) {
        super.setFrameOrigin(newOrigin)
        refreshPanel()
    }

    func containsWindowPoint(_ point: CGPoint) -> Bool {
        guard !isHiddenOrHasHiddenAncestor, bounds.width > 0, bounds.height > 0 else { return false }
        return pathProvider(bounds).contains(convert(point, from: nil))
    }

    func refreshPanel() { registeredPanel?.refreshMouseAcceptance() }
}
