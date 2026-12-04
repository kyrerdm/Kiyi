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
    var thumbnailSize: CGFloat = 84
    @ViewBuilder var artwork: (_ size: CGFloat) -> Artwork
    @ViewBuilder var spectrum: () -> Spectrum
    @ViewBuilder var progress: () -> Progress
    @ViewBuilder var controls: () -> Controls
    @ViewBuilder var lyrics: () -> Lyrics
    @ViewBuilder var status: () -> Status
    var body: some View {
        let thumbnail = min(112, max(64, thumbnailSize))
        VStack(spacing: 14) {
            if showArtwork && expanded && coverSize > 0 {
                artwork(coverSize).frame(width: coverSize, height: coverSize)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.22), radius: 16, y: 6)
            }
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    if showArtwork && !expanded {
                        artwork(thumbnail).frame(width: thumbnail, height: thumbnail)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).lineLimit(1).shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
                        Text(artist).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.88)).lineLimit(1).shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    spectrum().frame(width: 22, height: 18).foregroundStyle(.white.opacity(0.85))
                }.frame(height: showArtwork && !expanded ? thumbnail : (expanded ? 36 : 60)).padding(.leading, showArtwork && !expanded ? -4 : 0)
                progress().shadow(color: .black.opacity(0.55), radius: 1, y: 1).frame(height: 24)
                controls().shadow(color: .black.opacity(0.6), radius: 1.5, y: 1).frame(height: 44).font(.system(size: 23, weight: .semibold))
                lyrics()
                status()
            }.padding(16).frame(width: width)
                .background(KiyiLockGlassSurface(darkness: darkness))
        }.foregroundStyle(.white).tint(.white)
    }
}
