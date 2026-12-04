import SwiftUI
import Defaults

struct KiyiLockStatusRow: View {
    @ObservedObject private var battery = BatteryStatusViewModel.shared
    @ObservedObject private var airPods = AdaAirPods.shared
    var body: some View {
        HStack(spacing: 12) {
            Label("\(Int(battery.levelBattery))%", systemImage: battery.isPluggedIn ? "battery.100.bolt" : "battery.100")
            if let device = airPods.devices.first(where: { $0["connected"] == "true" }) {
                Label(device["Main"] ?? device["Left"] ?? device["name"] ?? "AirPods", systemImage: "airpodspro")
                    .lineLimit(1).truncationMode(.tail)
            }
        }.font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.82))
            .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

/// A passive top band. Its NSPanel ignores mouse events and cannot become key;
/// authentication and the native password/Touch ID region remain owned by macOS.
struct KiyiLockClockPanelView: View {
    @ObservedObject private var music = MusicManager.shared
    @Default(.kiyiLockClockStyle) private var style
    @Default(.kiyiLockClockSize) private var size
    @Default(.kiyiLockClockColor) private var color
    @Default(.kiyiLockClockSeconds) private var seconds
    @Default(.kiyiLockStatus) private var status
    @Default(.kiyiLanguage) private var language
    private var tint: Color {
        switch color {
        case "white": .white
        case "accent": .effectiveAccent
        default: music.hasLockTrack ? Color(nsColor: music.avgColor).opacity(0.85) : Color(red: 0.65, green: 0.85, blue: 0.95)
        }
    }
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Opaque in the native clock's band; feathered edges blend into the wallpaper.
                Color(red: 0.035, green: 0.045, blue: 0.055)
                    .overlay(tint.opacity(0.09))
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                                .init(color: .black, location: 0.13),
                                                .init(color: .black, location: 0.86),
                                                .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                TimelineView(.periodic(from: Date(timeIntervalSince1970: 0), by: seconds ? 1 : 60)) { context in
                    VStack(spacing: 12) {
                        KiyiLockClockFace(date: context.date, style: style,
                                          size: min(max(72, geometry.size.height * 0.52), min(140, max(72, size))), tint: tint,
                                          locale: Locale(identifier: language), seconds: seconds)
                        if status { KiyiLockStatusRow().frame(maxWidth: 350) }
                    }.padding(.horizontal, 24).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }.frame(width: geometry.size.width, height: geometry.size.height)
        }.environment(\.colorScheme, .dark).allowsHitTesting(false)
    }
}

struct KiyiLockDesignSettings: View {
    @ObservedObject private var music = MusicManager.shared
    @Default(.kiyiLockPlayerStyle) private var player
    @Default(.kiyiLockClockStyle) private var clock
    @Default(.kiyiLockClockSize) private var size
    @Default(.kiyiLockClockColor) private var color
    @Default(.kiyiLockClockSeconds) private var seconds
    @Default(.kiyiLockStatus) private var status
    @Default(.kiyiLanguage) private var language
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Oynatıcı tasarımı", selection: $player) {
                Text("Klasik").tag("classic")
                Text("Cam").tag("glass")
            }
            Picker("Saat tasarımı", selection: $clock) {
                Text("macOS saati").tag("system")
                Text("Cam").tag("glass")
                Text("Sade").tag("simple")
                Text("Dijital").tag("digital")
            }
            if clock != "system" {
                KiyiLockClockFace(date: Date(), style: clock,
                                  size: min(140, max(72, size)) * 0.55, tint: color == "white" ? .white : color == "accent" ? .effectiveAccent : Color(nsColor: music.avgColor), locale: Locale(identifier: language), seconds: seconds)
                    .padding(20).frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 18).fill(.black.opacity(0.85)))
                    .accessibilityLabel("Saat önizlemesi")
                AdaSettingSlider("Saat boyutu", value: $size, range: 72...140, step: 2)
                Picker("Saat rengi", selection: $color) {
                    Text("Albüm rengi").tag("artwork")
                    Text("Beyaz").tag("white")
                    Text("Vurgu rengi").tag("accent")
                }
                Toggle("Saniyeleri göster", isOn: $seconds)
                Text("Özel saat macOS 26 ve üzerindeki, en az 650 puan yüksekliğindeki ana ekranda gösterilir. Diğer ekranlarda macOS saati korunur.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Toggle("Pil ve bağlı kulaklık bilgisini göster", isOn: $status)
            Text("Parola ve Touch ID alanı macOS tarafından yönetilir. Kıyı bu alanı değiştirmez.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
