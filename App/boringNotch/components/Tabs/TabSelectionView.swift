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
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .coordinateSpace(name: "kiyiIslandTabs")
        }
        .frame(height: 26)
    }

    private func button(_ tab: TabModel, tabs: [TabModel], layout: KiyiTabStripLayout) -> some View {
        let selected = coordinator.currentView == tab.view
        let dragging = drag?.id == tab.id
        let index = tabs.firstIndex { $0.id == tab.id } ?? 0
        let translation = dragging ? (drag?.translation ?? 0) : 0
        let destination = layout.destination(from: index, translation: translation)
        let offset = min(CGFloat(tabs.count - 1 - index) * layout.stride,
                         max(-CGFloat(index) * layout.stride, translation))
            - CGFloat(destination - index) * layout.stride
        return TabButton(label: tab.label, icon: tab.icon, selected: selected, width: layout.buttonWidth) {
            guard drag == nil, Date().timeIntervalSince(lastDragEnd) > 0.15 else { return }
            coordinator.currentView = tab.view
        }
        .foregroundStyle(selected || dragging ? .white : .gray)
        .background(selected || dragging ? Color(nsColor: .secondarySystemFill) : .clear, in: Capsule())
        .offset(x: offset)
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

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
