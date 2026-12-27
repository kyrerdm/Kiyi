import Foundation

struct KiyiTabStripLayout {
    let buttonWidth: CGFloat
    let spacing: CGFloat
    let count: Int

    init(width: CGFloat, count: Int) {
        self.count = count
        let room = max(0, width)
        buttonWidth = min(28, room / CGFloat(max(1, count)))
        let preferredSpacing = CGFloat(max(2, 12 - max(0, count - 3) * 3))
        spacing = count > 1
            ? min(preferredSpacing, max(0, room - buttonWidth * CGFloat(count)) / CGFloat(count - 1))
            : 0
    }

    var stride: CGFloat { buttonWidth + spacing }

    func destination(from index: Int, translation: CGFloat) -> Int {
        guard stride > 0, translation.isFinite, count > 0 else { return index }
        let position = CGFloat(index) + translation / stride
        return Int(min(CGFloat(count - 1), max(0, position.rounded())))
    }

    static func resolvedOrder(stored: [String], defaults: [String]) -> [String] {
        var seen = Set<String>()
        return (stored + defaults).filter { defaults.contains($0) && seen.insert($0).inserted }
    }

    static func replacingVisible(in order: [String], with visible: [String]) -> [String] {
        let visibleIDs = Set(visible)
        var replacements = visible.makeIterator()
        return order.map { id in
            guard visibleIDs.contains(id) else { return id }
            return replacements.next() ?? id
        }
    }
}
