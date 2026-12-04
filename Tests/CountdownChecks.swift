import Foundation
@main struct CountdownChecks {
    static func main() throws {
        let start = Date(timeIntervalSince1970: 1000)
        var timer = KiyiCountdownState()
        timer.start(seconds: 60, at: start)
        precondition(timer.remaining(at: start.addingTimeInterval(20)) == 40)
        timer.pause(at: start.addingTimeInterval(20))
        precondition(timer.remaining(at: start.addingTimeInterval(200)) == 40)
        timer.resume(at: start.addingTimeInterval(200))
        precondition(timer.remaining(at: start.addingTimeInterval(230)) == 10)
        var restored = try JSONDecoder().decode(KiyiCountdownState.self, from: JSONEncoder().encode(timer))
        restored.validate()
        precondition(restored.expire(at: start.addingTimeInterval(250)))
        precondition(!restored.isActive)
        timer.start(seconds: .nan, at: start)
        precondition(timer.duration == 60)
        timer.start(seconds: 999999, at: start)
        precondition(timer.duration == 10800)
        timer.duration = .infinity; timer.validate(); precondition(!timer.isActive)
        timer.start(seconds: 60, at: start); timer.pausedRemaining = -1; timer.validate()
        precondition(!timer.isActive)
        print("PASS: countdown wall-clock timing, pause/resume, restoration, expiry and invalid values")
    }
}
