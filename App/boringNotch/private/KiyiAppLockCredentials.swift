import CommonCrypto
import Foundation
import Security

enum KiyiAppLockCredentialError: Error {
    case invalidPassword, unavailable
}

enum KiyiAppLockPINLength: Int, CaseIterable, Codable, Identifiable {
    case four = 4, six = 6, eight = 8

    var id: Self { self }

    func accepts(_ value: String) -> Bool {
        value.utf8.count == rawValue && value.utf8.allSatisfy { (48...57).contains($0) }
    }

    func digits(from value: String) -> String {
        String(decoding: value.utf8.lazy.filter { (48...57).contains($0) }.prefix(rawValue), as: UTF8.self)
    }
}

struct KiyiAppLockPasswordRecord: Codable {
    private let salt: Data
    private let verifier: Data
    private let pinLength: KiyiAppLockPINLength?
    private static let rounds: UInt32 = 600_000
    private static let saltSize = 16
    private static let verifierSize = Int(CC_SHA256_DIGEST_LENGTH)

    static func accepts(_ password: String) -> Bool {
        password.utf8.count <= 256 && password.count >= 8
    }

    static func create(_ password: String, pinLength: KiyiAppLockPINLength? = nil) throws -> Self {
        guard pinLength?.accepts(password) ?? accepts(password) else { throw KiyiAppLockCredentialError.invalidPassword }
        var salt = Data(count: saltSize)
        let status = salt.withUnsafeMutableBytes {
            SecRandomCopyBytes(kSecRandomDefault, saltSize, $0.baseAddress!)
        }
        guard status == errSecSuccess else { throw KiyiAppLockCredentialError.unavailable }
        return Self(salt: salt, verifier: try derive(password, salt: salt), pinLength: pinLength)
    }

    func matches(_ password: String) throws -> Bool {
        guard pinLength?.accepts(password) ?? Self.accepts(password) else { return false }
        guard salt.count == Self.saltSize, verifier.count == Self.verifierSize else {
            throw KiyiAppLockCredentialError.unavailable
        }
        let candidate = try Self.derive(password, salt: salt)
        var difference: UInt8 = 0
        for (actual, expected) in zip(candidate, verifier) { difference |= actual ^ expected }
        return difference == 0
    }

    private static func derive(_ password: String, salt: Data) throws -> Data {
        let input = Array(password.utf8)
        var output = Data(count: verifierSize)
        let status = input.withUnsafeBytes { passwordBytes in
            salt.withUnsafeBytes { saltBytes in
                output.withUnsafeMutableBytes { outputBytes in
                    CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                         passwordBytes.baseAddress?.assumingMemoryBound(to: CChar.self), input.count,
                                         saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                         CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds,
                                         outputBytes.bindMemory(to: UInt8.self).baseAddress, verifierSize)
                }
            }
        }
        guard status == kCCSuccess else { throw KiyiAppLockCredentialError.unavailable }
        return output
    }
}

/// A local login-Keychain item works with Kıyı’s ad-hoc signed distribution.
actor KiyiAppLockCredentials {
    private let service: String

    init(service: String = "local.kayra.adanotch.application-lock") {
        self.service = service
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "v1",
         kSecAttrSynchronizable as String: false]
    }

    func verify(_ password: String) throws -> Bool {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { throw KiyiAppLockCredentialError.unavailable }
        return try JSONDecoder().decode(KiyiAppLockPasswordRecord.self, from: data).matches(password)
    }

    func save(_ password: String, replacingExisting: Bool, pinLength: KiyiAppLockPINLength? = nil) throws {
        let data = try JSONEncoder().encode(KiyiAppLockPasswordRecord.create(password, pinLength: pinLength))
        var request = query
        request[kSecValueData as String] = data
        let status = SecItemAdd(request as CFDictionary, nil)
        if status == errSecDuplicateItem, replacingExisting {
            let update = [kSecValueData as String: data]
            guard SecItemUpdate(query as CFDictionary, update as CFDictionary) == errSecSuccess else {
                throw KiyiAppLockCredentialError.unavailable
            }
        } else if status != errSecSuccess {
            throw KiyiAppLockCredentialError.unavailable
        }
    }
}

struct KiyiAppLockProcess: Hashable {
    let bundleID: String
    let pid: Int32
    let launchedAt: Date?
}

struct KiyiAppLockSession {
    private(set) var granted = Set<KiyiAppLockProcess>()
    private var failures = 0
    private(set) var retryAt: TimeInterval = 0

    mutating func grant(_ process: KiyiAppLockProcess) { granted.insert(process) }
    mutating func revoke(_ process: KiyiAppLockProcess) { granted.remove(process) }
    mutating func revokeAll() { granted.removeAll() }

    mutating func recordFailure(at time: TimeInterval) {
        failures = min(8, failures + 1)
        if failures >= 3 { retryAt = time + min(60, 3 * pow(2, Double(failures - 3))) }
    }

    mutating func recordSuccess() {
        failures = 0
        retryAt = 0
    }
}
