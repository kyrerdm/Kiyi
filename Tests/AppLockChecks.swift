import Foundation

@main
struct AppLockChecks {
    static func main() throws {
        let password = "Kıyı-ölçüm-42"
        let first = try KiyiAppLockPasswordRecord.create(password)
        let second = try KiyiAppLockPasswordRecord.create(password)
        let serialized = try JSONEncoder().encode(first)
        let other = try JSONEncoder().encode(second)
        precondition(serialized != other, "Each password needs a new salt")
        precondition(!serialized.contains(Data(password.utf8)))
        let restored = try JSONDecoder().decode(KiyiAppLockPasswordRecord.self, from: serialized)
        let correct = try restored.matches(password)
        let incorrect = try restored.matches("another valid passphrase")
        precondition(correct && !incorrect)
        precondition(!KiyiAppLockPasswordRecord.accepts("short"))
        precondition(!KiyiAppLockPasswordRecord.accepts(String(repeating: "ö", count: 130)))

        var session = KiyiAppLockSession()
        let app = KiyiAppLockProcess(bundleID: "example.app", pid: 42, launchedAt: Date(timeIntervalSince1970: 1))
        let relaunched = KiyiAppLockProcess(bundleID: app.bundleID, pid: app.pid, launchedAt: Date(timeIntervalSince1970: 2))
        session.grant(app)
        precondition(session.granted.contains(app) && !session.granted.contains(relaunched))
        session.revoke(app)
        precondition(session.granted.isEmpty)
        session.grant(app)
        session.revokeAll()
        precondition(session.granted.isEmpty)

        for _ in 0..<2 { session.recordFailure(at: 100) }
        precondition(session.retryAt == 0)
        session.recordFailure(at: 100)
        precondition(session.retryAt == 103)
        session.recordFailure(at: 103)
        precondition(session.retryAt == 109)
        for _ in 0..<10 { session.recordFailure(at: 200) }
        precondition(session.retryAt == 260)
        session.recordSuccess()
        precondition(session.retryAt == 0)
        print("PASS: salted password verification, limits, process-scoped grants, revocation and retry delay")
    }
}
