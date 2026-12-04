import SwiftUI

struct KiyiLockGlassSurface: View {
    var darkness: Double
    var body: some View {
        if #available(macOS 26, *) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.clear)
                .glassEffect(.regular.tint(.black.opacity(0.6)), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 26).fill(.black.opacity(0.32 + min(1, max(0, darkness)) * 0.3)))
        } else {
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 26).fill(.black.opacity(0.48 + min(1, max(0, darkness)) * 0.3)))
                .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        }
    }
}

struct KiyiLockClockFace: View {
    let date: Date
    let style: String
    let size: CGFloat
    let tint: Color
    let locale: Locale
    var seconds = false
    private var time: String {
        let format = DateFormatter(); format.locale = locale; format.dateFormat = seconds ? "HH:mm:ss" : "HH:mm"
        return format.string(from: date)
    }
    private var face: Font {
        switch style {
        case "glass": .system(size: size, weight: .bold, design: .serif)
        case "digital": .system(size: size * 0.9, weight: .medium, design: .monospaced)
        default: .system(size: size, weight: .ultraLight, design: .rounded)
        }
    }
    var body: some View {
        VStack(spacing: 4) {
            Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale)))
                .font(.system(size: max(13, size * 0.18), weight: .medium, design: style == "glass" ? .serif : .default))
                .foregroundStyle(.white.opacity(0.78)).lineLimit(1).minimumScaleFactor(0.7)
            Text(time).font(face).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                .foregroundStyle(style == "glass" ? AnyShapeStyle(LinearGradient(
                    colors: [.white.opacity(0.95), tint.opacity(0.9), .white.opacity(0.55), tint],
                    startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(tint))
                .shadow(color: .black.opacity(style == "glass" ? 0.3 : 0.12), radius: style == "glass" ? 2 : 8, y: 2)
                .shadow(color: .white.opacity(style == "glass" ? 0.18 : 0), radius: 0.5, y: -1)
        }.accessibilityElement(children: .combine)
    }
}
