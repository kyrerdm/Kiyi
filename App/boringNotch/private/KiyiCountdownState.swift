import Foundation

struct KiyiCountdownState: Codable, Equatable {
    var duration: TimeInterval = 0
    var pausedRemaining: TimeInterval = 0
    var deadline: Date?
    var isActive: Bool { duration > 0 && (deadline != nil || pausedRemaining > 0) }
    var isRunning: Bool { deadline != nil }
    func remaining(at date: Date) -> TimeInterval {
        max(0, min(duration, deadline.map { $0.timeIntervalSince(date) } ?? pausedRemaining))
    }
    func fraction(at date: Date) -> Double { duration > 0 ? remaining(at: date) / duration : 0 }
    mutating func validate() {
        guard duration.isFinite, duration >= 1, duration <= 10800,
              pausedRemaining.isFinite, pausedRemaining >= 0, pausedRemaining <= duration,
              deadline?.timeIntervalSince1970.isFinite != false else { stop(); return }
    }
    mutating func start(seconds: TimeInterval, at date: Date) {
        let seconds = seconds.isFinite ? min(10800, max(1, seconds)) : 60
        duration = seconds; pausedRemaining = seconds; deadline = date.addingTimeInterval(seconds)
    }
    mutating func pause(at date: Date) { pausedRemaining = remaining(at: date); deadline = nil }
    mutating func resume(at date: Date) { if pausedRemaining > 0 { deadline = date.addingTimeInterval(pausedRemaining) } }
    mutating func stop() { duration = 0; pausedRemaining = 0; deadline = nil }
    mutating func expire(at date: Date) -> Bool {
        guard isRunning, remaining(at: date) <= 0 else { return false }
        stop(); return true
    }
}
