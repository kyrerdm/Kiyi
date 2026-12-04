import Foundation

struct KiyiLockGeometry {
    let frame: CGRect
    let cover: CGFloat
    let cardWidth: CGFloat
    let contentHeight: CGFloat
    init(screen: CGRect, width: CGFloat, requestedCover: CGFloat, glass: Bool,
         expanded: Bool, artwork: Bool, lyrics: Bool, status: Bool, clock: Bool, offset: CGFloat) {
        cardWidth = min(480, max(300, width.isFinite ? width : 320))
        let bottom = screen.minY + screen.height * 0.18
        let top = screen.minY + screen.height * (clock ? 0.66 : 0.78)
        let available = max(1, top - bottom)
        let cardHeight: CGFloat = glass ? 196 + (status ? 26 : 0) + (lyrics ? 58 : 0) : 126 + (lyrics ? 52 : 0)
        let hasCover = artwork && (!glass || expanded)
        let desired = expanded ? max(requestedCover, min(420, cardWidth * 1.12)) : requestedCover
        cover = hasCover ? max(0, min(desired, available - cardHeight - 14)) : 0
        contentHeight = cardHeight + (cover > 0 ? cover + 14 : 0)
        let panelWidth = max(cardWidth, cover) + 24
        let size = CGSize(width: min(screen.width - 32, panelWidth), height: min(available, contentHeight + 8))
        let center = glass && !expanded ? screen.minY + screen.height * 0.34 : (top + bottom) / 2
        let shift = offset.isFinite ? min(160, max(-160, offset)) : 0
        frame = CGRect(x: screen.midX - size.width / 2,
                       y: min(top - size.height, max(bottom, center - size.height / 2 - shift)),
                       width: size.width, height: size.height)
    }
}
