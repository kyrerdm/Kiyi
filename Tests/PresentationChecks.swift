import Foundation

@main struct PresentationChecks {
    static func main() {
        var policy = KiyiPresentationPolicy(startedAt: 100)
        for kind in [KiyiTransientKind.music, .battery, .airpods] {
            precondition(!policy.request(kind, now: 100.2, duration: 4, panelOpen: false))
        }
        precondition(policy.active == nil)
        precondition(policy.request(.hud, now: 100.3, duration: 1, panelOpen: false))
        precondition(policy.request(.music, now: 103, duration: 2, panelOpen: false))
        precondition(policy.request(.airpods, now: 103.1, duration: 4, panelOpen: false))
        precondition(!policy.request(.music, now: 103.2, duration: 2, panelOpen: false))
        precondition(!policy.request(.battery, now: 103.3, duration: 2, panelOpen: false))
        precondition(policy.request(.hud, now: 103.4, duration: 1, panelOpen: false))
        policy.finish(.airpods)
        precondition(policy.active == .hud, "A stale source cannot dismiss another source")
        precondition(!policy.request(.airpods, now: 105, duration: 4, panelOpen: true))
        precondition(!policy.request(.hud, now: 105, duration: 1, panelOpen: true))
        precondition(policy.request(.hud, now: 105, duration: 1, panelOpen: true, showHUDInOpenPanel: true))
        precondition(!policy.request(.music, now: 107, duration: 1, panelOpen: true, showHUDInOpenPanel: true))
        policy.clear()
        precondition(policy.active == nil)
        precondition(policy.request(.music, now: 108, duration: 2, panelOpen: false))
        print("PASS: quiet startup, immediate user HUD, one transient owner, priorities, panel suppression and stale dismissal guards")
    }
}
