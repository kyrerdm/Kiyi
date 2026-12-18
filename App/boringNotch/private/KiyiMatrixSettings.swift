import SwiftUI
import Defaults

extension Defaults.Keys {
    static let kiyiMatrixWidth = Key<Double>("kiyiMatrixWidth", default: 760)
    static let kiyiMatrixHeight = Key<Double>("kiyiMatrixHeight", default: 1)
    static let kiyiMatrixFont = Key<String>("kiyiMatrixFont", default: "pixel")
    static let kiyiMatrixTextSize = Key<Double>("kiyiMatrixTextSize", default: 27)
    static let kiyiMatrixDotPitch = Key<Double>("kiyiMatrixDotPitch", default: 3.5)
    static let kiyiMatrixGlow = Key<Double>("kiyiMatrixGlow", default: 0.25)
    static let kiyiMatrixTextColor = Key<String>("kiyiMatrixTextColor", default: "FFF0E3")
    static let kiyiMatrixAccentColor = Key<String>("kiyiMatrixAccentColor", default: "26FF6E")
    static let kiyiMatrixColorArtwork = Key<Bool>("kiyiMatrixColorArtwork", default: false)
    static let kiyiMatrixLyricLines = Key<Int>("kiyiMatrixLyricLines", default: 3)
}

enum KiyiMatrixPreferences {
    static var options: KiyiMatrixOptions {
        KiyiMatrixOptions(font: Defaults[.kiyiMatrixFont], textSize: Defaults[.kiyiMatrixTextSize], dotPitch: Defaults[.kiyiMatrixDotPitch], glow: Defaults[.kiyiMatrixGlow],
            textColor: color(Defaults[.kiyiMatrixTextColor], fallback: .white), accentColor: color(Defaults[.kiyiMatrixAccentColor], fallback: .green),
            colorArtwork: Defaults[.kiyiMatrixColorArtwork], lyricLines: Defaults[.kiyiMatrixLyricLines])
    }
    static func color(_ hex: String, fallback: NSColor) -> NSColor {
        guard hex.count == 6, let n = UInt32(hex,radix:16) else { return fallback }
        return NSColor(srgbRed:Double((n>>16)&255)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255,alpha:1)
    }
    static func hex(_ color: Color) -> String {
        guard let rgb=NSColor(color).usingColorSpace(.sRGB) else {return "FFFFFF"}
        return String(format:"%02X%02X%02X",Int((rgb.redComponent*255).rounded()),Int((rgb.greenComponent*255).rounded()),Int((rgb.blueComponent*255).rounded()))
    }
}

struct KiyiMatrixSettings: View {
    @Default(.kiyiMatrixWidth) private var width
    @Default(.kiyiMatrixHeight) private var height
    @Default(.kiyiMatrixFont) private var font
    @Default(.kiyiMatrixTextSize) private var textSize
    @Default(.kiyiMatrixDotPitch) private var pitch
    @Default(.kiyiMatrixGlow) private var glow
    @Default(.kiyiMatrixTextColor) private var textColor
    @Default(.kiyiMatrixAccentColor) private var accentColor
    @Default(.kiyiMatrixColorArtwork) private var colorArtwork
    @Default(.kiyiMatrixLyricLines) private var lines
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Picker("Matris fontu",selection:$font) {
                Text("Piksel").tag("pixel")
                Text("Menlo").tag("Menlo-Bold")
                Text("Monaco").tag("Monaco")
                Text("Helvetica Neue").tag("HelveticaNeue-Medium")
                Text("Avenir Next").tag("AvenirNext-DemiBold")
            }.pickerStyle(.menu)
            ColorPicker("Matris yazı rengi",selection:Binding(get:{Color(nsColor:KiyiMatrixPreferences.color(textColor,fallback:.white))},set:{textColor=KiyiMatrixPreferences.hex($0)}),supportsOpacity:false)
            ColorPicker("Matris vurgu rengi",selection:Binding(get:{Color(nsColor:KiyiMatrixPreferences.color(accentColor,fallback:.green))},set:{accentColor=KiyiMatrixPreferences.hex($0)}),supportsOpacity:false)
            AdaSettingSlider("Matris genişliği",value:$width,range:520...1000,step:10)
            AdaSettingSlider("Matris yüksekliği",value:$height,range:0.8...1.3,step:0.05,percent:true)
            AdaSettingSlider("Matris yazı boyutu",value:$textSize,range:18...40,step:1)
            AdaSettingSlider("LED nokta aralığı",value:$pitch,range:2.5...6,step:0.5)
            AdaSettingSlider("LED parlaması",value:$glow,range:0...1,step:0.05,percent:true)
            Toggle("Renkli LED kapak",isOn:$colorArtwork)
            Picker("Görünen söz satırları",selection:$lines) {Text("3").tag(3);Text("5").tag(5)}
            Text("Sözler açılınca kapak küçülür. Eşzamanlı sözlerde söylenen satır aydınlanır; söz bulunmazsa durum bilgisi gösterilir.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Button("Matris ayarlarını sıfırla") {
                Defaults.reset(.kiyiMatrixWidth,.kiyiMatrixHeight,.kiyiMatrixFont,.kiyiMatrixTextSize,.kiyiMatrixDotPitch,.kiyiMatrixGlow,.kiyiMatrixTextColor,.kiyiMatrixAccentColor,.kiyiMatrixColorArtwork,.kiyiMatrixLyricLines)
            }.buttonStyle(.bordered)
        }
    }
}
