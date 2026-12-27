//
//  TabSelectionView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import SwiftUI
import Defaults

private struct TabModel: Identifiable {
    let id: String
    let label: String
    let icon: String
    let view: NotchViews

    static let catalog = [
        TabModel(id: "home", label: "Home", icon: "house.fill", view: .home),
        TabModel(id: "shelf", label: "Shelf", icon: "tray.fill", view: .shelf),
        TabModel(id: "calendar", label: "Takvim", icon: "calendar", view: .calendar)
    ]
}

struct TabSelectionView: View {
    @ObservedObject private var coordinator = BoringViewCoordinator.shared
    @ObservedObject private var shelf = ShelfStateViewModel.shared
    @Default(.boringShelf) private var shelfEnabled
    @AppStorage("kiyiIslandTabOrder") private var storedOrder = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: TabDrag?
    @State private var lastDragEnd = Date.distantPast

    private struct TabDrag: Equatable {
        let id: String
        let translation: CGFloat
    }

    private var order: [String] {
        KiyiTabStripLayout.resolvedOrder(
            stored: storedOrder.split(separator: ",").map(String.init),
            defaults: TabModel.catalog.map(\.id)
        )
    }

    private var visibleTabs: [TabModel] {
        let showShelf = shelfEnabled && (coordinator.alwaysShowTabs || !shelf.isEmpty)
        return order.compactMap { id in
            TabModel.catalog.first { $0.id == id && ($0.view != .shelf || showShelf) }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let currentTabs = visibleTabs
            let layout = KiyiTabStripLayout(width: geometry.size.width, count: currentTabs.count)
            let preview = drag.map { reordered(currentTabs, moving: $0, layout: layout) } ?? currentTabs
            HStack(spacing: layout.spacing) {
                ForEach(preview) { tab in
                    button(tab, tabs: currentTabs, layout: layout)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: preview.map(\.id))
            .background {
                if let index = preview.firstIndex(where: { $0.view == coordinator.currentView }) {
                    let offset = drag?.id == preview[index].id
                        ? dragOffset(for: preview[index], in: currentTabs, layout: layout) : 0
                    KiyiTabDroplet(selection: coordinator.currentView, index: index,
                                   layout: layout, dragOffset: offset, animate: !reduceMotion && drag == nil)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .coordinateSpace(name: "kiyiIslandTabs")
        }
        .frame(height: 26)
    }

    private func button(_ tab: TabModel, tabs: [TabModel], layout: KiyiTabStripLayout) -> some View {
        let selected = coordinator.currentView == tab.view
        let dragging = drag?.id == tab.id
        return TabButton(label: tab.label, icon: tab.icon, selected: selected, width: layout.buttonWidth) {
            guard drag == nil, Date().timeIntervalSince(lastDragEnd) > 0.15 else { return }
            coordinator.currentView = tab.view
        }
        .foregroundStyle(selected || dragging ? .white : .gray)
        .background(dragging && !selected ? Color(nsColor: .secondarySystemFill) : .clear, in: Capsule())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: selected)
        .offset(x: dragOffset(for: tab, in: tabs, layout: layout))
        .zIndex(dragging ? 1 : 0)
        // A local gesture keeps reordering out of the file shelf's drop handlers.
        .simultaneousGesture(
            DragGesture(minimumDistance: 6, coordinateSpace: .named("kiyiIslandTabs"))
                .updating($drag) { value, state, _ in
                    state = TabDrag(id: tab.id, translation: value.translation.width)
                }
                .onEnded { value in
                    let move = TabDrag(id: tab.id, translation: value.translation.width)
                    lastDragEnd = Date()
                    save(reordered(tabs, moving: move, layout: layout))
                }
        )
        .accessibilityAction(named: Text("Sola taşı")) { move(tab, by: -1, in: tabs) }
        .accessibilityAction(named: Text("Sağa taşı")) { move(tab, by: 1, in: tabs) }
    }

    private func dragOffset(for tab: TabModel, in tabs: [TabModel], layout: KiyiTabStripLayout) -> CGFloat {
        guard let drag, drag.id == tab.id, let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return 0 }
        let translation = drag.translation
        let destination = layout.destination(from: index, translation: translation)
        let bounded = min(CGFloat(tabs.count - 1 - index) * layout.stride,
                          max(-CGFloat(index) * layout.stride, translation))
        return bounded - CGFloat(destination - index) * layout.stride
    }

    private func reordered(_ tabs: [TabModel], moving drag: TabDrag, layout: KiyiTabStripLayout) -> [TabModel] {
        guard let source = tabs.firstIndex(where: { $0.id == drag.id }) else { return tabs }
        let destination = layout.destination(from: source, translation: drag.translation)
        guard destination != source else { return tabs }
        var reordered = tabs
        reordered.insert(reordered.remove(at: source), at: destination)
        return reordered
    }

    private func move(_ tab: TabModel, by step: Int, in tabs: [TabModel]) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }), tabs.indices.contains(index + step) else { return }
        var reordered = tabs
        reordered.swapAt(index, index + step)
        save(reordered)
    }

    private func save(_ tabs: [TabModel]) {
        let newOrder = KiyiTabStripLayout.replacingVisible(in: order, with: tabs.map(\.id))
        let value = newOrder.joined(separator: ",")
        if value != storedOrder { storedOrder = value }
    }
}

/// Draw the highlight in tab-slot coordinates so panel resizing and changes
/// in spacing cannot restart the animation or pull it away from the selection.
private struct KiyiTabDroplet: View {
    let selection: NotchViews
    let index: Int
    let layout: KiyiTabStripLayout
    let dragOffset: CGFloat
    let animate: Bool

    @State private var frame: Position?
    @State private var previousSelection: NotchViews?
    @State private var previousIndex: Int?

    private struct Position {
        var front: CGFloat
        var rear: CGFloat
    }

    private struct Destination: Equatable {
        let selection: NotchViews
        let index: Int
        let animate: Bool
    }

    var body: some View {
        let resting = Position(front: CGFloat(index), rear: CGFloat(index))
        let position = (animate ? frame : nil) ?? resting
        let leading = layout.buttonWidth / 2 + dragOffset
        KiyiTabDropletShape(front: leading + position.front * layout.stride,
                            rear: leading + position.rear * layout.stride,
                            diameter: layout.buttonWidth)
            .fill(.linearGradient(colors: [.white.opacity(0.24), .white.opacity(0.11)],
                                  startPoint: .top, endPoint: .bottom))
            .task(id: Destination(selection: selection, index: index, animate: animate)) {
                await moveToSelection()
            }
    }

    @MainActor
    private func moveToSelection() async {
        guard !Task.isCancelled else { return }
        let oldIndex = previousIndex
        let selectionChanged = previousSelection != selection
        previousSelection = selection
        previousIndex = index
        guard animate, selectionChanged, let oldIndex, oldIndex != index else {
            frame = nil
            return
        }

        let start = frame ?? Position(front: CGFloat(oldIndex), rear: CGFloat(oldIndex))
        let target = CGFloat(index)
        let clock = ContinuousClock()
        let startTime = clock.now

        while !Task.isCancelled {
            let time = startTime.duration(to: clock.now).components
            let elapsed = Double(time.seconds) + Double(time.attoseconds) / 1e18
            // The final update explicitly discards the in-flight shape. A
            // cancelled task can't clear or overwrite a newer move.
            guard elapsed < 0.29 else {
                frame = nil
                return
            }

            func interpolate(from value: CGFloat, duration: Double) -> CGFloat {
                let progress = min(1, elapsed / duration)
                let eased = progress * progress * (3 - 2 * progress)
                return value + (target - value) * eased
            }
            frame = Position(front: interpolate(from: start.front, duration: 0.21),
                             rear: interpolate(from: start.rear, duration: 0.29))
            do {
                try await clock.sleep(for: .milliseconds(16))
            } catch {
                return
            }
        }
    }
}

private struct KiyiTabDropletShape: Shape {
    var front: CGFloat
    var rear: CGFloat
    var diameter: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = max(0, min(diameter / 2, rect.height / 2 - 1))
        guard radius > 0 else { return Path() }
        let difference = front - rear
        let stretch = min(radius * 0.65, abs(difference))
        if stretch < 0.4 {
            return Path(ellipseIn: CGRect(x: front - radius, y: rect.midY - radius,
                                          width: radius * 2, height: radius * 2))
        }
        // Draw from the larger, leading end. Mirror the same curve when
        // moving left so the thin end always follows the selected button.
        let direction: CGFloat = difference >= 0 ? 1 : -1
        let tailRadius = radius - min(radius * 0.32, stretch * 0.22)
        let tail = -stretch
        let y = rect.midY
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y - radius))
        path.addQuadCurve(to: CGPoint(x: tail, y: y - tailRadius),
                          control: CGPoint(x: tail * 0.55, y: y - radius * 0.77))
        path.addCurve(to: CGPoint(x: tail, y: y + tailRadius),
                      control1: CGPoint(x: tail - tailRadius * 1.33, y: y - tailRadius),
                      control2: CGPoint(x: tail - tailRadius * 1.33, y: y + tailRadius))
        path.addQuadCurve(to: CGPoint(x: 0, y: y + radius),
                          control: CGPoint(x: tail * 0.55, y: y + radius * 0.77))
        path.addCurve(to: CGPoint(x: 0, y: y - radius),
                      control1: CGPoint(x: radius * 1.33, y: y + radius),
                      control2: CGPoint(x: radius * 1.33, y: y - radius))
        path.closeSubpath()
        return path.applying(CGAffineTransform(a: direction, b: 0, c: 0, d: 1, tx: front, ty: 0))
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
