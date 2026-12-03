// Isolated test doubles: no Spotify access, Apple events or user-library changes.
import Foundation

final class XPCHelperClient {
    static let shared = XPCHelperClient()
    var favorite: Bool? = true
    var setCount = 0
    var onSet: (() async -> Void)?
    func spotifyFavorite(track: String) async -> Bool? { favorite }
    func setSpotifyFavorite(_ value: Bool, track: String) async -> Bool? {
        setCount += 1
        if let onSet { await onSet() }
        favorite = value
        return value
    }
}

final class AppleScriptHelper {
    static var shuffled = false
    static var commands = 0
    static var fail = false
    static func execute(_ text: String) async throws -> NSAppleEventDescriptor? {
        if fail { throw NSError(domain: "TestDenied", code: 1) }
        if text.contains("set desiredShuffle") {
            commands += 1
            shuffled.toggle()
        }
        return NSAppleEventDescriptor(boolean: shuffled)
    }
    static func executeVoid(_ text: String) async throws { _ = try await execute(text) }
}
