import AppKit
import ScreenSaver

/// Shared between Kıyı and the independently hosted ScreenSaverView. Only the
/// user's own module preferences are used; no app-group entitlement or network.
enum KiyiMatrixModule {
    static let identifier = "local.kayra.adanotch.MatrisScreenSaver"
    static let snapshotKey = "matrixSnapshotV1"
    static let artworkKey = "matrixArtworkV1"
    static let heartbeatKey = "matrixRuntimeHeartbeatV1"
    static let snapshotNotification = Notification.Name("local.kayra.adanotch.MatrisSnapshotV1")
    static let requestNotification = Notification.Name("local.kayra.adanotch.MatrisSnapshotRequestedV1")
    static let runtimeNotification = Notification.Name("local.kayra.adanotch.MatrisRuntimeChanged")
    static func defaults() -> ScreenSaverDefaults? { ScreenSaverDefaults(forModuleWithName: identifier) }
}

struct KiyiMatrixSnapshot: Codable {
    struct Line: Codable { var time: Double; var text: String }
    var version = 1
    var updatedAt: Double
    var title: String
    var artist: String
    var elapsed: Double
    var duration: Double
    var timestamp: Double
    var rate: Double
    var playing: Bool
    var lyrics: [Line]
    var plainLyrics: String
    var loading: Bool
    var showLyrics: Bool
    var artworkRevision: String
    var font: String
    var textSize: Double
    var dotPitch: Double
    var glow: Double
    var textColor: String
    var accentColor: String
    var colorArtwork: Bool
    var lyricLines: Int
    var language: String

    func isFresh(at now: Date) -> Bool {
        version == 1 && updatedAt.isFinite && now.timeIntervalSince1970 - updatedAt < 18 && now.timeIntervalSince1970 >= updatedAt - 5
    }
    static func decode(_ data: Data?) -> Self? {
        guard let data, data.count <= 256_000 else { return nil }
        guard var value=try? JSONDecoder().decode(Self.self,from:data),value.version==1 else {return nil}
        value.title=String(value.title.prefix(500));value.artist=String(value.artist.prefix(500))
        value.plainLyrics=String(value.plainLyrics.prefix(10_000));value.font=String(value.font.prefix(80));value.language=String(value.language.prefix(16))
        value.lyrics=Array(value.lyrics.prefix(200)).map{Line(time:$0.time,text:String($0.text.prefix(180)))}
        return value
    }
    static func color(_ hex: String, fallback: NSColor) -> NSColor {
        guard hex.count == 6, let n = UInt32(hex, radix: 16) else { return fallback }
        return NSColor(srgbRed:Double((n>>16)&255)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255,alpha:1)
    }
    var options: KiyiMatrixOptions {
        KiyiMatrixOptions(font:font, textSize:finite(textSize, fallback:27, range:18...40), dotPitch:finite(dotPitch, fallback:3.5, range:2.5...6), glow:finite(glow, fallback:0.25, range:0...1),
            textColor:Self.color(textColor,fallback:.white),accentColor:Self.color(accentColor,fallback:.green),colorArtwork:colorArtwork,lyricLines:min(5,max(3,lyricLines)),language:language)
    }
    func track(at date: Date, artwork: NSImage?) -> KiyiMatrixTrack {
        let d = finite(duration,fallback:0,range:0...604800)
        let start = finite(elapsed,fallback:0,range:0...d)
        let advance = playing && timestamp.isFinite ? max(0,date.timeIntervalSince1970-timestamp)*finite(rate,fallback:1,range:0...4) : 0
        return KiyiMatrixTrack(title:title,artist:artist,artwork:artwork,elapsed:min(d,start+advance),duration:d,playing:playing,
            lyrics:lyrics.filter{$0.time.isFinite && $0.time>=0}.prefix(600).map{(time:$0.time,text:$0.text)},plainLyrics:plainLyrics,loading:loading,
            emptyLyrics:Self.message("lyrics",language:language),loadingLyrics:Self.message("loading",language:language))
    }
    private func finite(_ n: Double, fallback: Double, range: ClosedRange<Double>) -> Double { n.isFinite ? min(range.upperBound,max(range.lowerBound,n)) : fallback }
    static func message(_ key: String, language: String) -> String {
        let lang = language.hasPrefix("de") ? "de" : language.hasPrefix("tr") ? "tr" : "en"
        let messages = [
            "open":["tr":"KIYI'YI AÇ","en":"OPEN KIYI","de":"KIYI ÖFFNEN"],
            "waiting":["tr":"MÜZİK İÇİN KIYI AÇIK OLMALI","en":"KEEP KIYI OPEN FOR LIVE MUSIC","de":"KIYI FÜR LIVE-MUSIK GEÖFFNET LASSEN"],
            "lyrics":["tr":"EŞZAMANLI SÖZ BULUNAMADI","en":"NO SYNCED LYRICS AVAILABLE","de":"KEIN SYNCHRONISIERTER LIEDTEXT"],
            "loading":["tr":"SÖZLER YÜKLENİYOR","en":"LOADING LYRICS","de":"LIEDTEXT WIRD GELADEN"]
        ]
        return messages[key]?[lang] ?? "KIYI"
    }
}

/// The same full-screen compositor is used by the .saver and Kıyı's preview.
@MainActor enum KiyiMatrixFullScreen {
    static func draw(in context: CGContext, bounds: CGRect, snapshot: KiyiMatrixSnapshot?, artwork: NSImage?, at date: Date, reduceMotion: Bool) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let fresh = snapshot?.isFresh(at:date) == true ? snapshot : nil
        let language = snapshot?.language ?? Locale.preferredLanguages.first ?? "en"
        let track = fresh?.track(at:date,artwork:artwork) ?? KiyiMatrixTrack(title:KiyiMatrixSnapshot.message("open",language:language),artist:KiyiMatrixSnapshot.message("waiting",language:language),elapsed:0,duration:0,playing:false)
        let logical = CGSize(width:760,height:760*bounds.height/bounds.width)
        context.saveGState()
        context.translateBy(x:bounds.minX,y:bounds.minY)
        context.scaleBy(x:bounds.width/logical.width,y:bounds.height/logical.height)
        KiyiMatrixRenderer.draw(in:context,size:logical,track:track,options:snapshot?.options ?? KiyiMatrixOptions(),showLyrics:fresh?.showLyrics ?? false,showArtwork:true,
            phase:reduceMotion ? 0 : date.timeIntervalSince1970,fullScreen:true)
        context.restoreGState()
    }
}
