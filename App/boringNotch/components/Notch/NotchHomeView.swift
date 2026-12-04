//
//  NotchHomeView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-18.
//  Modified by Harsh Vardhan Goswami & Richard Kunkli & Mustafa Ramadan
//

import Combine
import Defaults
import SwiftUI

// MARK: - Music Player Components

struct MusicPlayerView: View {
    @EnvironmentObject var vm: BoringViewModel
    let albumArtNamespace: Namespace.ID

    var body: some View {
        MusicControlsView(albumArtNamespace: albumArtNamespace)
            .padding(.horizontal, 6)
    }
}

struct AlbumArtView: View {
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject var vm: BoringViewModel
    let albumArtNamespace: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if Defaults[.lightingEffect] {
                albumArtBackground
            }
            albumArtButton
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: ObjectIdentifier(musicManager.albumArt))
    }

    private var albumArtBackground: some View {
        Image(nsImage: musicManager.albumArt)
            .resizable()
            .clipped()
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Defaults[.cornerRadiusScaling]
                        ? MusicPlayerImageSizes.cornerRadiusInset.opened
                        : MusicPlayerImageSizes.cornerRadiusInset.closed)
            )
            .aspectRatio(1, contentMode: .fit)
            .blur(radius: 19)
            .opacity(musicManager.isPlaying ? 0.32 : 0)
    }

    private var albumArtButton: some View {
        Button {
            musicManager.openMusicApp()
        } label: {
            ZStack(alignment: .bottomTrailing) {
                albumArtImage
                appIconOverlay
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Müzik uygulamasını aç")
    }

    private var albumArtImage: some View {
        Image(nsImage: musicManager.albumArt)
            .resizable()
            .aspectRatio(1, contentMode: .fit)
            .clipped()
            .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Defaults[.cornerRadiusScaling]
                        ? MusicPlayerImageSizes.cornerRadiusInset.opened
                        : MusicPlayerImageSizes.cornerRadiusInset.closed)
            )
    }

    @ViewBuilder
    private var appIconOverlay: some View {
        if vm.notchState == .open && !musicManager.usingAppIconForArtwork, let source = musicManager.bundleIdentifier, source != "com.spotify.client" {
            AppIcon(for: source)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 13, height: 13)
                .padding(2)
                .background(.black.opacity(0.52), in: RoundedRectangle(cornerRadius: 7))
                .padding(4)
                .transition(.opacity)
                .zIndex(2)
        }
    }
}

struct MusicControlsView: View {
    let albumArtNamespace: Namespace.ID
    @ObservedObject var musicManager = MusicManager.shared
        @EnvironmentObject var vm: BoringViewModel
        @ObservedObject var webcamManager = WebcamManager.shared
    @State private var sliderValue: Double = 0
    @State private var dragging: Bool = false
    @State private var lastDragged: Date = .distantPast
    @Default(.musicControlSlots) private var slotConfig
    @Default(.musicControlSlotLimit) private var slotLimit

    @Default(.kiyiDesign) private var design
    @Default(.kiyiFlowCoverSize) private var flowCover
    @Default(.kiyiFlowCoverOnRight) private var flowRight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var flow: Bool { design == "flow" }

    var body: some View {
        Group {
            if flow {
                KiyiFlowPlayerLayout(coverSize: flowCover, coverOnRight: flowRight) {
                    AlbumArtView(vm: vm, albumArtNamespace: albumArtNamespace)
                } info: {
                    songInfo
                } progress: {
                    musicSlider
                } controls: {
                    slotToolbar
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    songInfoAndSlider
                    slotToolbar
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .buttonStyle(PlainButtonStyle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: musicManager.songTitle + musicManager.artistName)
    }

    @Default(.kiyiCoverSize) private var configuredCoverSize
    @Default(.kiyiCoverOnRight) private var coverOnRight

    private var coverDimension: CGFloat {
        min(configuredCoverSize, max(40, vm.notchSize.height - vm.effectiveClosedNotchHeight - 85),
            max(40, (vm.notchSize.width - 180) * 0.35))
    }

    private var songInfoAndSlider: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                if !coverOnRight {
                    AlbumArtView(vm: vm, albumArtNamespace: albumArtNamespace)
                        .frame(width: coverDimension, height: coverDimension)
                }
                songInfo
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .layoutPriority(1)
                AudioSpectrumView(isPlaying: $musicManager.isPlaying)
                    .frame(width: 20, height: 14)
                    .foregroundStyle(Defaults[.coloredSpectrogram] ? Color(nsColor: musicManager.avgColor) : .gray)
                    .accessibilityHidden(true)
                if coverOnRight {
                    AlbumArtView(vm: vm, albumArtNamespace: albumArtNamespace)
                        .frame(width: coverDimension, height: coverDimension)
                }
            }
            .frame(height: coverDimension)
            .clipped()
            musicSlider
        }
    }

    private var songInfo: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(musicManager.songTitle)
                .font(.system(size: flow ? 17 : 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail).contentTransition(.opacity)
            Text(musicManager.artistName)
                .font(.system(size: flow ? 14 : 12))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
                .truncationMode(.tail)
            if Defaults[.enableLyrics] {
                TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
                    Text(musicManager.isFetchingLyrics ? KiyiL("Sözler yükleniyor…")
                         : musicManager.lyricLine(at: musicManager.estimatedPlaybackPosition(at: timeline.date)))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(1)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .center)
    }

    private var musicSlider: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !musicManager.isPlaying)) { timeline in
            MusicSliderView(
                sliderValue: $sliderValue,
                duration: $musicManager.songDuration,
                lastDragged: $lastDragged,
                color: musicManager.avgColor,
                dragging: $dragging,
                currentDate: timeline.date,
                timestampDate: musicManager.timestampDate,
                elapsedTime: musicManager.elapsedTime,
                playbackRate: musicManager.playbackRate,
                isPlaying: musicManager.isPlaying,
                horizontalDesign: flow
            ) { newValue in
                MusicManager.shared.seek(to: newValue)
            }
            .id(musicManager.songTitle + musicManager.artistName)
            .frame(height: flow ? 34 : 15)
        }
    }

    private var slotToolbar: some View {
        let slots = activeSlots
        return HStack(spacing: 0) {
            ForEach(Array(slots.enumerated()), id: \.offset) { index, slot in
                slotView(for: slot)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .help(LocalizedStringKey(slot.label))
                    .accessibilityLabel(LocalizedStringKey(slot.label))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 32, maxHeight: 32, alignment: .center)
    }

    private var activeSlots: [MusicControlButton] {
        let sanitizedLimit = min(
            max(slotLimit, MusicControlButton.minSlotCount),
            MusicControlButton.maxSlotCount
        )
        let padded = slotConfig.padded(to: sanitizedLimit, filler: .none)
        let result = Array(padded.prefix(sanitizedLimit))
        // If calendar and camera are both visible alongside music, hide the edge slots
        let shouldHideEdges = Defaults[.showCalendar] && Defaults[.showMirror] && webcamManager.cameraAvailable && vm.isCameraExpanded
        if shouldHideEdges && result.count >= 5 {
            return Array(result.dropFirst().dropLast())
        }

        return result
    }

    @ViewBuilder
    private func slotView(for slot: MusicControlButton) -> some View {
        switch slot {
        case .shuffle:
            HoverButton(icon: "shuffle", iconColor: musicManager.isShuffled ? .red : .primary, scale: .medium) {
                MusicManager.shared.toggleShuffle()
            }
        case .previous:
            HoverButton(icon: "backward.fill", scale: .medium) {
                MusicManager.shared.previousTrack()
            }
        case .playPause:
            HoverButton(icon: musicManager.isPlaying ? "pause.fill" : "play.fill", scale: .large) {
                MusicManager.shared.togglePlay()
            }
        case .next:
            HoverButton(icon: "forward.fill", scale: .medium) {
                MusicManager.shared.nextTrack()
            }
        case .repeatMode:
            HoverButton(icon: repeatIcon, iconColor: repeatIconColor, scale: .medium) {
                MusicManager.shared.toggleRepeat()
            }
        case .volume:
            VolumeControlView()
        case .audioOutput:
            KiyiAudioOutputMenu()
        case .favorite:
            FavoriteControlButton()
        case .goBackward:
            HoverButton(icon: "gobackward.15", scale: .medium) {
                MusicManager.shared.skip(seconds: -15)
            }
        case .goForward:
            HoverButton(icon: "goforward.15", scale: .medium) {
                MusicManager.shared.skip(seconds: 15)
            }
        case .none:
            Color.clear.frame(height: 1)
        }
    }

    private var repeatIcon: String {
        switch musicManager.repeatMode {
        case .off:
            return "repeat"
        case .all:
            return "repeat"
        case .one:
            return "repeat.1"
        }
    }

    private var repeatIconColor: Color {
        switch musicManager.repeatMode {
        case .off:
            return .primary
        case .all, .one:
            return .red
        }
    }
}

struct FavoriteControlButton: View {
    @ObservedObject var musicManager = MusicManager.shared

    var body: some View {
        HoverButton(icon: iconName, iconColor: iconColor, scale: .medium) {
            MusicManager.shared.toggleFavoriteTrack()
        }
        .disabled(!musicManager.canFavoriteTrack)
        .opacity(musicManager.canFavoriteTrack ? 1 : 0.35)
    }

    private var iconName: String {
        musicManager.isFavoriteTrack ? "heart.fill" : "heart"
    }

    private var iconColor: Color {
        musicManager.isFavoriteTrack ? .red : .primary
    }
}

private extension Array where Element == MusicControlButton {
    func padded(to length: Int, filler: MusicControlButton) -> [MusicControlButton] {
        if count >= length { return self }
        return self + Array(repeating: filler, count: length - count)
    }
}

// MARK: - Volume Control View

struct VolumeControlView: View {
    @ObservedObject var musicManager = MusicManager.shared
    @State private var volumeSliderValue: Double = 0.5
    @State private var dragging: Bool = false
    @State private var showVolumeSlider: Bool = false
    @State private var lastVolumeUpdateTime: Date = Date.distantPast
    private let volumeUpdateThrottle: TimeInterval = 0.1
    
    var body: some View {
        HStack(spacing: 4) {
            Button(action: {
                if musicManager.volumeControlSupported {
                    withAnimation(.easeInOut(duration: 0.12)) {
                        showVolumeSlider.toggle()
                    }
                }
            }) {
                Image(systemName: volumeIcon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(musicManager.volumeControlSupported ? .white : .gray)
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(!musicManager.volumeControlSupported)
            .frame(width: 24)

            if showVolumeSlider && musicManager.volumeControlSupported {
                CustomSlider(
                    value: $volumeSliderValue,
                    range: 0.0...1.0,
                    color: .white,
                    dragging: $dragging,
                    lastDragged: .constant(Date.distantPast),
                    onValueChange: { newValue in
                        MusicManager.shared.setVolume(to: newValue)
                    },
                    onDragChange: { newValue in
                        let now = Date()
                        if now.timeIntervalSince(lastVolumeUpdateTime) > volumeUpdateThrottle {
                            MusicManager.shared.setVolume(to: newValue)
                            lastVolumeUpdateTime = now
                        }
                    }
                )
                .frame(width: 48, height: 8)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .clipped()
        .onReceive(musicManager.$volume) { volume in
            if !dragging {
                volumeSliderValue = volume
            }
        }
        .onReceive(musicManager.$volumeControlSupported) { supported in
            if !supported {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showVolumeSlider = false
                }
            }
        }
        .onChange(of: showVolumeSlider) { _, isShowing in
            if isShowing {
                // Sync volume from app when slider appears
                Task {
                    await MusicManager.shared.syncVolumeFromActiveApp()
                }
            }
        }
        .onDisappear {
            // volumeUpdateTask?.cancel() // No longer needed
        }
    }
    
    
    private var volumeIcon: String {
        if !musicManager.volumeControlSupported {
            return "speaker.slash"
        } else if volumeSliderValue == 0 {
            return "speaker.slash.fill"
        } else if volumeSliderValue < 0.33 {
            return "speaker.1.fill"
        } else if volumeSliderValue < 0.66 {
            return "speaker.2.fill"
        } else {
            return "speaker.3.fill"
        }
    }
}

// MARK: - Main View

struct NotchHomeView: View {
    @EnvironmentObject var vm: BoringViewModel
    @ObservedObject var webcamManager = WebcamManager.shared
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    let albumArtNamespace: Namespace.ID

    var body: some View {
        Group {
            if !coordinator.firstLaunch {
                mainContent
            }
        }
        // simplified: use a straightforward opacity transition
        .transition(.opacity)
    }

    private var shouldShowCamera: Bool {
        Defaults[.showMirror] && webcamManager.cameraAvailable && vm.isCameraExpanded
    }

    private var mainContent: some View {
        HStack(alignment: .top, spacing: (shouldShowCamera && Defaults[.showCalendar]) ? 10 : 15) {
            MusicPlayerView(albumArtNamespace: albumArtNamespace)

            if Defaults[.showCalendar] {
                CalendarView()
                    .frame(width: shouldShowCamera ? 170 : 215)
                    .onHover { isHovering in
                        vm.isHoveringCalendar = isHovering
                    }
                    .environmentObject(vm)
                    .transition(.opacity)
            }

            if shouldShowCamera {
                CameraPreviewView(webcamManager: webcamManager)
                    .scaledToFit()
                    .opacity(vm.notchState == .closed ? 0 : 1)
                    .blur(radius: vm.notchState == .closed ? 20 : 0)
                    .animation(.interactiveSpring(response: 0.32, dampingFraction: 0.76, blendDuration: 0), value: shouldShowCamera)
            }
        }
        .transition(.opacity)
    }
}

struct MusicSliderView: View {
    @Binding var sliderValue: Double
    @Binding var duration: Double
    @Binding var lastDragged: Date
    var color: NSColor
    @Binding var dragging: Bool
    let currentDate: Date
    let timestampDate: Date
    let elapsedTime: Double
    let playbackRate: Double
    let isPlaying: Bool
    var horizontalDesign = false
    var onValueChange: (Double) -> Void


    var body: some View {
        Group {
            if horizontalDesign {
                VStack(spacing: 7) {
                    seekSlider
                    HStack {
                        Text(timeString(from: sliderValue))
                        Spacer()
                        Text(timeString(from: max(0, duration - sliderValue)))
                    }
                }
            } else {
                HStack(spacing: 7) {
                    Text(timeString(from: sliderValue)).frame(minWidth: 27, alignment: .leading)
                    seekSlider
                    Text("−" + timeString(from: max(0, duration - sliderValue))).frame(minWidth: 32, alignment: .trailing)
                }
            }
        }
        .font(.system(size: horizontalDesign ? 10 : 9, weight: .medium).monospacedDigit())
        .foregroundStyle(.white.opacity(horizontalDesign ? 0.6 : 0.42))
        .onChange(of: currentDate, initial: true) { updatePosition() }
        .onChange(of: elapsedTime) { updatePosition() }
        .onChange(of: isPlaying) { updatePosition() }
    }

    private var seekSlider: some View {
        CustomSlider(value: $sliderValue, range: 0...max(1, duration), allowsTrackpadSeeking: true,
            color: Defaults[.sliderColor] == .albumArt
                ? Color(nsColor: color).ensureMinimumBrightness(factor: 0.8)
                : Defaults[.sliderColor] == .accent ? .effectiveAccent : .white,
            dragging: $dragging, lastDragged: $lastDragged, onValueChange: onValueChange)
            .frame(height: 10).disabled(duration <= 0).accessibilityLabel("Oynatma konumu")
    }

    private func updatePosition() {
        guard !dragging, timestampDate.timeIntervalSince(lastDragged) > -1 else { return }
        sliderValue = MusicManager.shared.estimatedPlaybackPosition(at: currentDate)
    }

    func timeString(from seconds: Double) -> String {
        let totalMinutes = Int(seconds) / 60
        let remainingSeconds = Int(seconds) % 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
        } else {
            return String(format: "%d:%02d", minutes, remainingSeconds)
        }
    }
}

struct CustomSlider: View {
    @State private var scrollCommit: Task<Void, Never>?
    @State private var scrollOwnsDrag = false
    @Binding var value: Double
    var range: ClosedRange<Double>
    var allowsTrackpadSeeking = false
    var color: Color = .white
    @Binding var dragging: Bool
    @Binding var lastDragged: Date
    var onValueChange: ((Double) -> Void)?
    var onDragChange: ((Double) -> Void)?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = CGFloat(dragging ? 9 : 5)
            let rangeSpan = range.upperBound - range.lowerBound

            let progress = rangeSpan == .zero ? 0 : (value - range.lowerBound) / rangeSpan
            let filledTrackWidth = min(max(progress, 0), 1) * width

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(.gray.opacity(0.3))
                    .frame(height: height)

                Rectangle()
                    .fill(color)
                    .frame(width: filledTrackWidth, height: height)
            }
            .cornerRadius(height / 2)
            .frame(height: 10)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        scrollCommit?.cancel()
                        scrollOwnsDrag = false
                        dragging = true
                        let newValue = range.lowerBound + Double(gesture.location.x / width) * rangeSpan
                        value = min(max(newValue, range.lowerBound), range.upperBound)
                        onDragChange?(value)
                    }
                    .onEnded { _ in
                        onValueChange?(value)
                        dragging = false
                        lastDragged = Date()
                    }
            )
            .background(KiyiTrackpadSeek(active: allowsTrackpadSeeking) { delta in
                guard rangeSpan > 0 else { return }
                scrollCommit?.cancel()
                scrollOwnsDrag = true
                dragging = true
                value = min(range.upperBound, max(range.lowerBound, value + delta))
                lastDragged = Date()
                onDragChange?(value)
                scrollCommit = Task { @MainActor in
                    do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
                    onValueChange?(value)
                    lastDragged = Date()
                    dragging = false
                    scrollOwnsDrag = false
                }
            })
            .onDisappear {
                scrollCommit?.cancel()
                if scrollOwnsDrag { dragging = false; scrollOwnsDrag = false }
            }
            .animation(.easeOut(duration: 0.14), value: dragging)
            .accessibilityRepresentation {
                Slider(value: Binding(get: { value }, set: { selected in
                    value = selected
                    lastDragged = Date()
                    onValueChange?(selected)
                }), in: range)
                .labelsHidden()
            }
        }
    }
}
