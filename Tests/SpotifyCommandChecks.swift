import Foundation
import Combine

@main
struct SpotifyCommandChecks {
    @MainActor static func main() async throws {
        guard let controller = NowPlayingController(observePlayback: false, spotifyIsRunning: { true }) else {
            fatalError("MediaRemote framework unavailable in test environment")
        }
        var state = PlaybackState(bundleIdentifier: "")
        let subscription = controller.playbackStatePublisher.sink { state = $0 }
        func update(_ json: String) async throws {
            let payload = try JSONDecoder().decode(NowPlayingUpdate.self, from: Data(json.utf8))
            await controller.handleAdapterUpdate(payload)
        }
        try await update(#"{"payload":{"bundleIdentifier":"com.spotify.client","title":"Track A","artist":"Artist A","shuffleMode":1},"diff":false}"#)
        precondition(controller.supportsFavorite && state.isFavorite)
        try await update(#"{"payload":{"elapsedTime":42},"diff":true}"#)
        precondition(state.isFavorite, "Position updates must preserve the heart")
        await controller.setFavorite(false)
        precondition(!state.isFavorite && XPCHelperClient.shared.setCount == 1)
        await controller.setFavorite(true)
        precondition(state.isFavorite && XPCHelperClient.shared.setCount == 2)
        await controller.toggleShuffle()
        precondition(state.isShuffled && AppleScriptHelper.commands == 1)
        try await update(#"{"payload":{"bundleIdentifier":"com.spotify.client","title":"Track A","artist":"Artist A","elapsedTime":43},"diff":false}"#)
        precondition(state.isShuffled && state.isFavorite, "A full stream snapshot without Spotify control fields must preserve confirmed states")
        await controller.toggleShuffle()
        precondition(!state.isShuffled && AppleScriptHelper.commands == 2)
        AppleScriptHelper.fail = true
        await controller.toggleShuffle()
        precondition(!state.isShuffled && AppleScriptHelper.commands == 2, "Denied commands must not fake success")
        AppleScriptHelper.fail = false
        XPCHelperClient.shared.onSet = {
            XPCHelperClient.shared.favorite = false
            try? await update(#"{"payload":{"title":"Track B","artist":"Artist B"},"diff":true}"#)
        }
        await controller.setFavorite(true)
        precondition(state.title == "Track B" && !state.isFavorite, "A late command must not alter the next track")
        XPCHelperClient.shared.onSet = nil
        try await update(#"{"payload":{"bundleIdentifier":"com.example.browser","title":"Video"},"diff":false}"#)
        precondition(!controller.supportsFavorite && !state.isFavorite)
        withExtendedLifetime(subscription) {}
        print("PASS: actual NowPlayingController Spotify favorites, stream preservation, verified shuffle toggles, denied commands, late-track guards and dynamic capabilities")
    }
}
