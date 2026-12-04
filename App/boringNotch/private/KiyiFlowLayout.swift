import SwiftUI

/// Shared production layout; also rendered by standalone layout checks.
struct KiyiFlowPlayerLayout<Artwork: View, Info: View, Progress: View, Controls: View>: View {
    let coverSize: CGFloat
    let coverOnRight: Bool
    @ViewBuilder let artwork: () -> Artwork
    @ViewBuilder let info: () -> Info
    @ViewBuilder let progress: () -> Progress
    @ViewBuilder let controls: () -> Controls

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 330
            let size = min(coverSize, max(48, geometry.size.height - 4),
                           max(48, geometry.size.width * (compact ? 0.25 : 0.34)))
            if compact {
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        if !coverOnRight { artwork().frame(width: min(size, 68), height: min(size, 68)) }
                        info().frame(maxWidth: .infinity, alignment: .leading)
                        if coverOnRight { artwork().frame(width: min(size, 68), height: min(size, 68)) }
                    }
                    progress().frame(height: 34)
                    controls().frame(height: 32)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                HStack(spacing: 20) {
                    if !coverOnRight { artwork().frame(width: size, height: size) }
                    VStack(alignment: .leading, spacing: 0) {
                        info().frame(height: 48, alignment: .topLeading)
                        Spacer(minLength: 8)
                        progress().frame(height: 34)
                        Spacer(minLength: 8)
                        controls().frame(height: 36)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if coverOnRight { artwork().frame(width: size, height: size) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
    }
}

/// Code-drawn preview: no third-party branding or embedded screenshot.
struct KiyiDesignMiniature: View {
    let flow: Bool
    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 18).fill(.black)
            RoundedRectangle(cornerRadius: 7).fill(.black).frame(width: 96, height: 15)
            VStack(spacing: 10) {
                HStack { Image(systemName: "house.fill"); Spacer(); Image(systemName: "battery.75percent") }
                    .font(.system(size: 8)).foregroundStyle(.white.opacity(0.7))
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: flow ? 10 : 6)
                        .fill(LinearGradient(colors: [.teal.opacity(0.8), .indigo.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Image(systemName: "music.note").foregroundStyle(.white.opacity(0.85)))
                        .frame(width: flow ? 64 : 28, height: flow ? 64 : 28)
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(.white.opacity(0.85)).frame(width: 70, height: 5)
                        Capsule().fill(.white.opacity(0.35)).frame(width: 46, height: 4)
                        if flow { Capsule().fill(.teal.opacity(0.8)).frame(height: 3); transport }
                    }
                    Spacer(minLength: 0)
                }
                if !flow { Capsule().fill(.white.opacity(0.5)).frame(height: 3); transport }
            }.padding(14).padding(.top, 4)
        }.frame(height: 132).allowsHitTesting(false).accessibilityHidden(true)
    }
    private var transport: some View {
        HStack { Spacer(); Image(systemName: "backward.fill"); Spacer(); Image(systemName: "pause.fill"); Spacer(); Image(systemName: "forward.fill"); Spacer() }
            .font(.system(size: 10)).foregroundStyle(.white.opacity(0.8))
    }
}

struct KiyiMinimalNotice: View {
    let title: String
    let artist: String
    var fontSize: CGFloat = 13
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "music.note").font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Text(artist.isEmpty ? title : title + " · " + artist)
                .font(.system(size: fontSize, weight: .medium)).foregroundStyle(.white.opacity(0.78))
                .lineLimit(1).truncationMode(.tail).contentTransition(.opacity)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).frame(height: 22)
        .animation(reduceMotion || !animated ? nil : .easeOut(duration: 0.2), value: title + artist)
        .accessibilityElement(children: .combine)
    }
}
