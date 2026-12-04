import SwiftUI

/// Shared by the real player and its render checks. Text and controls never
/// inherit the artwork's scale; only the artwork yields when height is limited.
struct KiyiLockPlayerLayout<Artwork: View, Spectrum: View, Progress: View, Controls: View, Lyrics: View, Status: View>: View {
    var title: String
    var artist: String
    var expanded: Bool
    var showArtwork: Bool
    var width: CGFloat
    var coverSize: CGFloat
    var darkness: Double
    @ViewBuilder var artwork: (_ size: CGFloat) -> Artwork
    @ViewBuilder var spectrum: () -> Spectrum
    @ViewBuilder var progress: () -> Progress
    @ViewBuilder var controls: () -> Controls
    @ViewBuilder var lyrics: () -> Lyrics
    @ViewBuilder var status: () -> Status
    var body: some View {
        VStack(spacing: 14) {
            if expanded && showArtwork {
                artwork(coverSize).frame(width: coverSize, height: coverSize)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.22), radius: 16, y: 8)
            }
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    if showArtwork && !expanded {
                        artwork(60).frame(width: 60, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                        Text(artist).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.82)).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    spectrum().frame(width: 22, height: 18).foregroundStyle(.white.opacity(0.85))
                }.frame(height: 60)
                progress().frame(height: 24)
                controls().frame(height: 44).font(.system(size: 23, weight: .semibold))
                lyrics()
                status()
            }.padding(20).frame(width: width)
                .background(KiyiLockGlassSurface(darkness: darkness))
        }.foregroundStyle(.white).tint(.white)
    }
}
