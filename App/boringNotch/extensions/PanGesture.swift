//
//  PanGesture.swift
//  boringNotch
//
//  Created by Richard Kunkli on 21/08/2024.
//

import AppKit
import SwiftUI

/// Assign a trackpad sequence at finger-down and lock its direction once
/// intentional motion is clear. A scroll that started elsewhere stays there.
struct KiyiTrackpadSequence {
    enum Axis { case horizontal, vertical }

    private var tracking = false
    private var directionLocked = false

    mutating func delta(axis: Axis, phase: NSEvent.Phase, beganInside: Bool,
                        horizontal: CGFloat, vertical: CGFloat) -> CGFloat? {
        if phase.contains(.began) {
            reset()
            tracking = beganInside
        } else if phase.contains(.ended) || phase.contains(.cancelled) || phase.contains(.mayBegin) {
            reset()
        }

        guard tracking, phase.contains(.began) || phase.contains(.changed) else { return nil }
        let primary = axis == .horizontal ? horizontal : vertical
        let cross = axis == .horizontal ? vertical : horizontal
        if !directionLocked {
            if abs(cross) > 0.25, abs(cross) >= abs(primary) * 1.5 { reset() }
            guard tracking, abs(primary) > 0.25, abs(primary) >= abs(cross) * 1.5 else { return nil }
            directionLocked = true
        }
        return primary
    }

    mutating func reset() { tracking = false; directionLocked = false }
}

/// Attach only to the open island's header. The rest of the panel remains
/// available for scrolling, seeking, dragging files and pressing controls.
struct KiyiPanelCloseGesture: NSViewRepresentable {
    let enabled: Bool
    let threshold: CGFloat
    let close: () -> Void

    func makeNSView(context: Context) -> KiyiPanelCloseGestureView { KiyiPanelCloseGestureView() }

    func updateNSView(_ view: KiyiPanelCloseGestureView, context: Context) {
        view.enabled = enabled
        view.threshold = threshold
        view.close = close
    }
}

final class KiyiPanelCloseGestureView: NSView {
    var enabled = false {
        didSet { if !enabled { sequence.reset(); distance = 0 } }
    }
    var threshold: CGFloat = 200
    var close: (() -> Void)?
    private var sequence = KiyiTrackpadSequence()
    private var distance: CGFloat = 0
    private var monitor: Any?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopMonitoring()
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self else { return event }
            self.handle(event)
            return event
        }
    }

    private func handle(_ event: NSEvent) {
        guard enabled, let window, window.isVisible, event.window === window,
              event.hasPreciseScrollingDeltas, event.momentumPhase.isEmpty else { return }
        if event.phase.contains(.began) { distance = 0 }
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        guard let delta = sequence.delta(axis: .vertical, phase: event.phase, beganInside: inside,
                                         horizontal: event.scrollingDeltaX, vertical: event.scrollingDeltaY) else { return }
        distance = max(0, distance - delta)
        guard distance >= max(24, threshold) else { return }
        sequence.reset()
        distance = 0
        close?()
    }

    private func stopMonitoring() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        sequence.reset()
        distance = 0
    }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
}
