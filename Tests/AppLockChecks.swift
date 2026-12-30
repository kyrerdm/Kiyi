import Foundation

@main
struct AppLockChecks {
    static func main() async throws {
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
        for length in KiyiAppLockPINLength.allCases {
            let pin = String("01234567".prefix(length.rawValue))
            let record = try KiyiAppLockPasswordRecord.create(pin, pinLength: length)
            let correct = try record.matches(pin)
            let wrongLength = try record.matches(pin + "9")
            precondition(correct && !wrongLength)
            precondition(!length.accepts(String(repeating: "a", count: length.rawValue)))
            precondition(length.digits(from: "x0123456789") == pin)
        }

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

        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let file = folder.appending(path: "verifier.json")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = KiyiAppLockCredentials(file: file)
        try await store.save("0421", replacingExisting: false, pinLength: .four)
        let reopened = KiyiAppLockCredentials(file: file)
        let valid = try await reopened.verify("0421")
        let invalid = try await reopened.verify("1240")
        let permissions = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? NSNumber
        precondition(valid && !invalid && permissions?.intValue == 0o600)
        print("PASS: salted PIN verification, private verifier persistence, process-scoped grants and retry delay")
    }
}
