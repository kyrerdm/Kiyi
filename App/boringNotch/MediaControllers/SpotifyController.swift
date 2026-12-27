//
//  SpotifyController.swift
//  boringNotch
//
//  Created by Alexander on 2025-03-29.
//

import Foundation
import Combine
import SwiftUI

class SpotifyController: MediaControllerProtocol {
    @MainActor
    func setFavorite(_ favorite: Bool) async {
        guard !favoriteCommandInFlight, isActive() else { return }
        favoriteCommandInFlight = true
        favoriteRefreshTask?.cancel()
        favoriteRefreshTask = nil
        defer { favoriteCommandInFlight = false }
        let track = playbackState.title
        let artist = playbackState.artist
        let result = await XPCHelperClient.shared.setSpotifyFavorite(favorite, track: track)
        guard playbackState.title == track, playbackState.artist == artist else { return }
        if let result { playbackState.isFavorite = result }
        if result != favorite { NSSound.beep() }
    }

    // MARK: - Properties
    @Published private var playbackState: PlaybackState = PlaybackState(
        bundleIdentifier: "com.spotify.client"
    )
    
    var playbackStatePublisher: AnyPublisher<PlaybackState, Never> {
        $playbackState.eraseToAnyPublisher()
    }

    var supportsVolumeControl: Bool {
        return true
    }

    var supportsFavorite: Bool { true }

    private var favoriteCommandInFlight = false
    private var shuffleCommandInFlight = false
    private var refreshInFlight = false
    private var refreshPending = false
    private var lastFavoriteRefresh = Date.distantPast
    private var favoriteRefreshTask: Task<Void, Never>?
    private var pollingTask: Task<Void, Never>?

    private var notificationTask: Task<Void, Never>?
    
    // Constant for time between command and update
    private let commandUpdateDelay: Duration = .milliseconds(25)

    private var lastArtworkURL: String?
    private var artworkFetchTask: Task<Void, Never>?
    
    init() {
        setupPlaybackStateChangeObserver()
        // Spotify's distributed notifications can be missed while its
        // process is restarting. Poll metadata independently of Accessibility.
        pollingTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                await self?.updatePlaybackInfo()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
    
    private func setupPlaybackStateChangeObserver() {
        notificationTask = Task { @Sendable [weak self] in
            let notifications = DistributedNotificationCenter.default().notifications(
                named: NSNotification.Name("com.spotify.client.PlaybackStateChanged")
            )
            
            for await _ in notifications {
                await self?.updatePlaybackInfo()
            }
        }
    }
    
    deinit {
        notificationTask?.cancel()
        pollingTask?.cancel()
        favoriteRefreshTask?.cancel()
        artworkFetchTask?.cancel()
    }
    
    // MARK: - Protocol Implementation
    func play() async { await executeCommand("play") }
    func pause() async { await executeCommand("pause") }
    func togglePlay() async { await executeCommand("playpause") }
    func nextTrack() async { await executeCommand("next track") }
    func previousTrack() async {
        await executeAndRefresh("previous track")
    }
    
    func seek(to time: Double) async {
        await executeAndRefresh("set player position to \(time)")
    }
    
    @MainActor
    func toggleShuffle() async {
        guard !shuffleCommandInFlight, isActive() else { return }
        shuffleCommandInFlight = true
        defer { shuffleCommandInFlight = false }
        let command = """
        tell application id "com.spotify.client"
            set desiredShuffle to not shuffling
            set shuffling to desiredShuffle
            return shuffling
        end tell
        """
        guard let result = try? await AppleScriptHelper.execute(command) else {
            NSSound.beep()
            return
        }
        playbackState.isShuffled = result.booleanValue
    }
    
    func toggleRepeat() async {
        await executeAndRefresh("set repeating to not repeating")
    }
    
    func setVolume(_ level: Double) async {
        let clampedLevel = max(0.0, min(1.0, level))
        let volumePercentage = Int(clampedLevel * 100)
        await executeCommand("set sound volume to \(volumePercentage)")
        try? await Task.sleep(for: commandUpdateDelay)
        await updatePlaybackInfo()
    }
    
    func isActive() -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == playbackState.bundleIdentifier }
    }
    
    @MainActor
    func updatePlaybackInfo() async {
        guard isActive(), !Task.isCancelled else { return }
        if refreshInFlight {
            refreshPending = true
            return
        }
        refreshInFlight = true
        repeat {
            refreshPending = false
            await refreshPlaybackInfo()
        } while refreshPending && !Task.isCancelled && isActive()
        refreshInFlight = false
    }

    @MainActor
    private func refreshPlaybackInfo() async {
        guard let descriptor = try? await fetchPlaybackInfoAsync() else { return }
        guard descriptor.numberOfItems >= 10, !Task.isCancelled else { return }
        
        let isPlaying = descriptor.atIndex(1)?.booleanValue ?? false
        let currentTrack = descriptor.atIndex(2)?.stringValue ?? "Unknown"
        let currentTrackArtist = descriptor.atIndex(3)?.stringValue ?? "Unknown"
        let currentTrackAlbum = descriptor.atIndex(4)?.stringValue ?? "Unknown"
        let currentTime = descriptor.atIndex(5)?.doubleValue ?? 0
        let duration = (descriptor.atIndex(6)?.doubleValue ?? 0)/1000
        let isShuffled = descriptor.atIndex(7)?.booleanValue ?? false
        let isRepeating = descriptor.atIndex(8)?.booleanValue ?? false
        let volumePercentage = descriptor.atIndex(9)?.int32Value ?? 50
        let artworkURL = descriptor.atIndex(10)?.stringValue ?? ""
        
        var state = PlaybackState(
            bundleIdentifier: "com.spotify.client",
            isPlaying: isPlaying,
            title: currentTrack,
            artist: currentTrackArtist,
            album: currentTrackAlbum,
            currentTime: currentTime,
            duration: duration,
            playbackRate: 1,
            isShuffled: shuffleCommandInFlight ? playbackState.isShuffled : isShuffled,
            repeatMode: isRepeating ? .all : .off,
            lastUpdated: Date(),
            artwork: nil,
            volume: Double(volumePercentage) / 100.0
        )

        let sameTrack = currentTrack == playbackState.title && currentTrackArtist == playbackState.artist
        state.isFavorite = sameTrack && playbackState.isFavorite

        if artworkURL == lastArtworkURL, let existingArtwork = self.playbackState.artwork {
            state.artwork = existingArtwork
        }

        playbackState = state
        if !sameTrack {
            favoriteRefreshTask?.cancel()
            favoriteRefreshTask = nil
            lastFavoriteRefresh = .distantPast
        }
        if favoriteRefreshTask == nil && !favoriteCommandInFlight && currentTrack != "Unknown",
           Date().timeIntervalSince(lastFavoriteRefresh) >= 8 {
                lastFavoriteRefresh = Date()
                favoriteRefreshTask = Task { @MainActor [weak self] in
                    let favorite = await XPCHelperClient.shared.spotifyFavorite(track: currentTrack)
                    guard !Task.isCancelled, let self else { return }
                    self.favoriteRefreshTask = nil
                    guard !self.favoriteCommandInFlight,
                          self.playbackState.title == currentTrack,
                          self.playbackState.artist == currentTrackArtist else { return }
                    if let favorite, self.playbackState.isFavorite != favorite {
                        self.playbackState.isFavorite = favorite
                    }
                }
        }

        if !artworkURL.isEmpty, let url = URL(string: artworkURL) {
            guard artworkURL != lastArtworkURL || state.artwork == nil else { return }
            artworkFetchTask?.cancel()

            let currentState = state

            artworkFetchTask = Task {
                do {
                    let data = try await ImageService.shared.fetchImageData(from: url)

                    await MainActor.run { [weak self] in
                        guard let self = self else { return }
                        guard self.playbackState.title == currentState.title,
                              self.playbackState.artist == currentState.artist else { return }
                        var updatedState = self.playbackState
                        updatedState.artwork = data
                        self.playbackState = updatedState
                        self.lastArtworkURL = artworkURL
                        self.artworkFetchTask = nil
                    }
                } catch {
                    await MainActor.run { [weak self] in
                        self?.artworkFetchTask = nil
                    }
                }
            }
        }
    }
    
// MARK: - Private Methods
    
    private func executeCommand(_ command: String) async {
        let script = "tell application id \"com.spotify.client\" to \(command)"
        try? await AppleScriptHelper.executeVoid(script)
    }

    private func executeAndRefresh(_ command: String) async {
        await executeCommand(command)
        try? await Task.sleep(for: commandUpdateDelay)
        await updatePlaybackInfo()
    }
    
    private func fetchPlaybackInfoAsync() async throws -> NSAppleEventDescriptor? {
        let script = """
        tell application id "com.spotify.client"
            try
                set playerState to player state is playing
                set currentTrackName to name of current track
                set currentTrackArtist to artist of current track
                set currentTrackAlbum to album of current track
                set trackPosition to player position
                set trackDuration to duration of current track
                set shuffleState to shuffling
                set repeatState to repeating
                set currentVolume to sound volume
                set artworkURL to artwork url of current track
                return {playerState, currentTrackName, currentTrackArtist, currentTrackAlbum, trackPosition, trackDuration, shuffleState, repeatState, currentVolume, artworkURL}
            on error
                return {false, "Unknown", "Unknown", "Unknown", 0, 0, false, false, 50, ""}
            end try
        end tell
        """
        
        return try await AppleScriptHelper.execute(script)
    }
    
}
