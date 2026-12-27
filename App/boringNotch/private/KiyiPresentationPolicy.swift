import Foundation

enum KiyiTransientKind: Equatable {
    case music, battery, airpods, hud
    var priority: Int {
        switch self { case .music: 0; case .battery: 1; case .airpods: 2; case .hud: 3 }
    }
}

/// One owner for temporary island content; no delayed startup replay queue.
struct KiyiPresentationPolicy {
    let readyAt: TimeInterval
    private(set) var active: KiyiTransientKind?
    private var expiresAt: TimeInterval = 0
    init(startedAt: TimeInterval) { readyAt = startedAt + 2.5 }
    mutating func request(_ kind: KiyiTransientKind, now: TimeInterval, duration: TimeInterval, panelOpen: Bool, showHUDInOpenPanel: Bool = false) -> Bool {
        guard !panelOpen || (kind == .hud && showHUDInOpenPanel),
              kind == .hud || now >= readyAt else { return false }
        if let active, now < expiresAt, kind.priority < active.priority { return false }
        active = kind
        expiresAt = now + duration
        return true
    }
    mutating func finish(_ kind: KiyiTransientKind) {
        if active == kind { active = nil; expiresAt = 0 }
    }
    mutating func clear() { active = nil; expiresAt = 0 }
}
