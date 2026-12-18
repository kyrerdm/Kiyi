import AppKit
import SwiftUI

/// An original 5×7 bitmap alphabet. No game fonts or external assets are bundled.
enum KiyiPixelAlphabet {
    static let rows: [Character: [UInt8]] = {
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:./−-!?,' "
        let patterns = [
            "14,17,17,31,17,17,17", "30,17,17,30,17,17,30", "14,17,16,16,16,17,14", "30,17,17,17,17,17,30",
            "31,16,16,30,16,16,31", "31,16,16,30,16,16,16", "14,17,16,23,17,17,15", "17,17,17,31,17,17,17",
            "14,4,4,4,4,4,14", "7,2,2,2,18,18,12", "17,18,20,24,20,18,17", "16,16,16,16,16,16,31",
            "17,27,21,21,17,17,17", "17,25,21,19,17,17,17", "14,17,17,17,17,17,14", "30,17,17,30,16,16,16",
            "14,17,17,17,21,18,13", "30,17,17,30,20,18,17", "15,16,16,14,1,1,30", "31,4,4,4,4,4,4",
            "17,17,17,17,17,17,14", "17,17,17,17,17,10,4", "17,17,17,21,21,21,10", "17,17,10,4,10,17,17",
            "17,17,10,4,4,4,4", "31,1,2,4,8,16,31", "14,17,19,21,25,17,14", "4,12,4,4,4,4,14",
            "14,17,1,2,4,8,31", "30,1,1,14,1,1,30", "2,6,10,18,31,2,2", "31,16,16,30,1,1,30",
            "14,16,16,30,17,17,14", "31,1,2,4,8,8,8", "14,17,17,14,17,17,14", "14,17,17,15,1,1,14",
            "0,4,4,0,4,4,0", "0,0,0,0,0,4,4", "1,2,2,4,8,8,16", "0,0,0,31,0,0,0", "0,0,0,31,0,0,0",
            "4,4,4,4,4,0,4", "14,17,1,2,4,0,4", "0,0,0,0,4,4,8", "4,4,8,0,0,0,0", "0,0,0,0,0,0,0"
        ]
        return Dictionary(uniqueKeysWithValues: zip(letters, patterns).map { ($0, $1.split(separator: ",").map { UInt8($0)! }) })
    }()
    static func glyph(_ character: Character) -> [UInt8] {
        let decomposed = String(character).decomposedStringWithCanonicalMapping
        let base = Character(String(decomposed.unicodeScalars.first ?? UnicodeScalar(32)!))
        var result = [UInt8](repeating: 0, count: 2) + (rows[base] ?? rows["?"]!) + [0, 0]
        if "ÖÜÄ".contains(character) { result[0] = 10 }
        if character == "İ" { result[0] = 4 }
        if character == "Ğ" { result[0] = 10; result[1] = 4 }
        if "ÇŞ".contains(character) { result[9] = 4; result[10] = 8 }
        return result
    }
}

struct KiyiMatrixOptions {
    var font = "pixel"
    var textSize: CGFloat = 27
    var dotPitch: CGFloat = 3.5
    var glow: CGFloat = 0.25
    var textColor: NSColor = NSColor(red: 1, green: 0.94, blue: 0.89, alpha: 1)
    var accentColor: NSColor = NSColor(red: 0.15, green: 1, blue: 0.43, alpha: 1)
    var colorArtwork = false
    var lyricLines = 3
}

struct KiyiMatrixTrack {
    var title: String
    var artist: String
    var artwork: NSImage?
    var elapsed: Double
    var duration: Double
    var playing: Bool
    var lyrics: [(time: Double, text: String)] = []
    var plainLyrics = ""
    var loading = false
    var emptyLyrics = ""
    var loadingLyrics = ""
}

struct KiyiMatrixGeometry {
    let frame: CGRect
    init(screen: CGRect, width: CGFloat, lyrics: Bool, offset: CGFloat, heightFactor: CGFloat = 1) {
        let w = min(max(1, screen.width - 48), min(1000, max(520, width.isFinite ? width : 760)))
        let available = max(1, screen.height * 0.46)
        let h = min(available, w * (lyrics ? 0.51 : 0.36) * min(1.3,max(0.8,heightFactor.isFinite ? heightFactor : 1)))
        let bottom = screen.minY + screen.height * 0.26
        let top = screen.minY + screen.height * 0.72
        let shift = min(160, max(-160, offset.isFinite ? offset : 0))
        frame = CGRect(x: screen.midX - w / 2, y: min(top - h, max(bottom, screen.minY + screen.height * 0.49 - h / 2 - shift)), width: w, height: h)
    }
}

/// Stable three/five-line window. Unsynchronised lyrics are shown without fake highlighting.
enum KiyiMatrixLyrics {
    static func window(_ lines: [(time: Double, text: String)], elapsed: Double, count: Int) -> [(text: String, active: Bool)] {
        guard !lines.isEmpty else { return [] }
        let current = lines.lastIndex(where: { $0.time <= elapsed })
        let anchor = current ?? 0
        let n = min(5, max(3, count))
        let start = min(max(0, anchor - n / 2), max(0, lines.count - n))
        return lines[start..<min(lines.count, start + n)].enumerated().map { (text: $0.element.text, active: start + $0.offset == current) }
    }
}

/// A single LED surface for both album art and typography. Its raster is bounded
/// to 360×200 cells; it never allocates a full-screen Retina bitmap per frame.
@MainActor enum KiyiMatrixRenderer {
    static func draw(in ctx: CGContext, size: CGSize, track: KiyiMatrixTrack, options: KiyiMatrixOptions, showLyrics: Bool, showArtwork: Bool, phase: Double) {
        guard size.width > 0, size.height > 0 else { return }
        let requestedPitch = max(2.5, min(6, options.dotPitch))
        let lyricSlots = CGFloat(min(5,max(3,options.lyricLines)))
        let lyricFont = min(options.textSize,max(10,(size.height - min(76,size.height * 0.23) - 86) / lyricSlots * 0.35))
        // Keep at least one raster cell per bitmap-font stroke at compact sizes.
        let pitch = min(requestedPitch,max(1,(showLyrics ? lyricFont : options.textSize * 0.82) / 9))
        let cols = min(360, max(1, Int(size.width / pitch)))
        let rows = min(200, max(1, Int(size.height / pitch)))
        let space = CGColorSpaceCreateDeviceRGB()
        guard let source = CGContext(data: nil, width: cols, height: rows, bitsPerComponent: 8, bytesPerRow: cols * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let bytes = source.data else { return }
        source.scaleBy(x: CGFloat(cols) / size.width, y: CGFloat(rows) / size.height)
        source.translateBy(x: 0, y: size.height); source.scaleBy(x: 1, y: -1)
        source.setAllowsAntialiasing(false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: source, flipped: true)
        content(in: source, size: size, track: track, options: options, showLyrics: showLyrics, showArtwork: showArtwork, phase: phase)
        NSGraphicsContext.restoreGraphicsState()
        let pixels = bytes.assumingMemoryBound(to: UInt8.self)
        let dx = size.width / CGFloat(cols), dy = size.height / CGFloat(rows)
        let radius = min(dx, dy) * 0.35
        ctx.saveGState()
        ctx.setFillColor(NSColor.black.cgColor); ctx.fill(CGRect(origin: .zero, size: size))
        for y in 0..<rows {
            for x in 0..<cols {
                let i = (y * cols + x) * 4
                let r = CGFloat(pixels[i]) / 255, g = CGFloat(pixels[i+1]) / 255, b = CGFloat(pixels[i+2]) / 255
                let strength = max(r, max(g, b))
                // The flipped source context already stores the top row first.
                let rect = CGRect(x: (CGFloat(x)+0.5)*dx-radius, y: (CGFloat(y)+0.5)*dy-radius, width: radius*2, height: radius*2)
                if strength > 0.025 {
                    if options.glow > 0 {
                        ctx.setFillColor(red:r,green:g,blue:b,alpha:min(0.22, options.glow * 0.2))
                        ctx.fillEllipse(in: rect.insetBy(dx: -radius * 0.8, dy: -radius * 0.8))
                    }
                    ctx.setFillColor(red:r,green:g,blue:b,alpha:1)
                } else { ctx.setFillColor(NSColor(white:0.035, alpha:1).cgColor) }
                ctx.fillEllipse(in:rect)
            }
        }
        ctx.restoreGState()
    }

    private static func content(in ctx: CGContext, size: CGSize, track: KiyiMatrixTrack, options o: KiyiMatrixOptions, showLyrics: Bool, showArtwork: Bool, phase: Double) {
        let pad: CGFloat = 22, gap: CGFloat = 24
        let textSize = min(42, max(18, o.textSize))
        let cover = showLyrics ? min(76, size.height * 0.23) : min(size.height - pad * 2, size.width * 0.34)
        var x = pad
        if showArtwork {
            let r = CGRect(x:pad, y:pad, width:cover, height:cover)
            if let image = track.artwork {
                ctx.saveGState(); ctx.clip(to:r)
                image.draw(in:r, from:.zero, operation:.copy, fraction:1, respectFlipped:true, hints:[.interpolation:NSImageInterpolation.low])
                if !o.colorArtwork {
                    ctx.setBlendMode(.saturation); ctx.setFillColor(NSColor.white.cgColor);ctx.fill(r)
                    ctx.setBlendMode(.multiply);ctx.setFillColor(o.textColor.cgColor);ctx.fill(r)
                }
                ctx.restoreGState()
            } else {
                ctx.setFillColor(o.textColor.withAlphaComponent(0.15).cgColor);ctx.fill(r)
                text("♪", at:CGPoint(x:r.midX-15,y:r.midY-20), width:40, size:36, options:o, color:o.textColor, ctx:ctx, phase:0, forceSystem:true)
            }
            x += cover + gap
        }
        let contentWidth = size.width - x - pad
        let titleSize = showLyrics ? min(textSize, 24) : textSize
        text(track.title, at:CGPoint(x:x,y:pad), width:contentWidth, size:titleSize, options:o, color:o.textColor, ctx:ctx, phase:phase)
        text(track.artist, at:CGPoint(x:x,y:pad + titleSize * 1.5), width:contentWidth, size:titleSize * 0.82, options:o, color:o.textColor.withAlphaComponent(0.78), ctx:ctx, phase:phase)
        let barY = showLyrics ? pad + cover + 12 : pad + cover * 0.65
        let barX = showLyrics ? pad : x
        let barW = size.width - barX - pad
        let duration = track.duration.isFinite ? max(0,track.duration) : 0
        let elapsed = track.elapsed.isFinite ? min(duration,max(0,track.elapsed)) : 0
        ctx.setFillColor(o.accentColor.withAlphaComponent(0.13).cgColor);ctx.fill(CGRect(x:barX,y:barY,width:barW,height:5))
        ctx.setFillColor(o.accentColor.cgColor);ctx.fill(CGRect(x:barX,y:barY,width:duration>0 ? barW*elapsed/duration : 0,height:5))
        if !showLyrics {
            text(time(elapsed)+" / "+time(duration), at:CGPoint(x:x,y:barY+15),width:contentWidth,size:textSize*0.88,options:o,color:o.textColor,ctx:ctx,phase:0)
            for i in 0..<6 {
                let height = track.playing ? 5 + (sin(phase*3 + Double(i)*1.7)+1)*10 : 5
                ctx.setFillColor(o.accentColor.cgColor)
                ctx.fill(CGRect(x:x+CGFloat(i)*12,y:size.height-pad-CGFloat(height),width:7,height:height))
            }
        } else {
            let window = KiyiMatrixLyrics.window(track.lyrics,elapsed:elapsed,count:o.lyricLines)
            let start = barY + 15
            let available = max(30,size.height-start-pad)
            let slot = available / CGFloat(window.isEmpty ? 3 : window.count)
            let font = min(textSize, max(14,slot*0.35))
            if !window.isEmpty {
                let activeTime = track.lyrics.last(where: { $0.time <= elapsed })?.time ?? elapsed
                let reveal = track.playing ? min(1,max(0,(elapsed-activeTime)/0.25)) : 1
                for (i,line) in window.enumerated() {
                    let wrappedLines = wrapped(line.text,width:size.width-pad*2,size:font,options:o)
                    for (row,value) in wrappedLines.prefix(2).enumerated() {
                        text(value,at:CGPoint(x:pad,y:start+CGFloat(i)*slot+CGFloat(row)*font*1.25),width:size.width-pad*2,size:font,options:o,color:o.textColor.withAlphaComponent(line.active ? 0.27 + 0.73 * reveal : 0.27),ctx:ctx,phase:0)
                    }
                }
            } else {
                let fallback = track.loading ? track.loadingLyrics : track.plainLyrics.isEmpty ? track.emptyLyrics : track.plainLyrics
                let lines = wrapped(fallback, width:size.width-pad*2,size:font,options:o)
                for (i,line) in lines.prefix(3).enumerated() {
                    text(line,at:CGPoint(x:pad,y:start+CGFloat(i)*slot),width:size.width-pad*2,size:font,options:o,color:o.textColor.withAlphaComponent(0.75),ctx:ctx,phase:0)
                }
            }
        }
    }
    static func progressRect(size: CGSize, lyrics: Bool, artwork: Bool) -> CGRect {
        let cover = lyrics ? min(76,size.height*0.23) : min(size.height-44,size.width*0.34)
        let x:CGFloat = lyrics || !artwork ? 22 : 22+cover+24
        let y:CGFloat = lyrics ? 22+cover+12 : 22+cover*0.65
        return CGRect(x:x,y:y,width:max(1,size.width-x-22),height:5)
    }
    static func time(_ value: Double) -> String { let n = Int(value.isFinite ? max(0,min(604800,value)) : 0);return "\(n/60):"+String(format:"%02d",n%60) }
    private static func wrapped(_ value: String,width:CGFloat,size:CGFloat,options:KiyiMatrixOptions)->[String] {
        let capacity = max(8,Int(width / (size * 0.7)))
        var lines=[String](),line=""
        for word in value.split(whereSeparator:{$0.isWhitespace}) {
            if line.count + word.count + 1 > capacity && !line.isEmpty {lines.append(line);line=""}
            line += (line.isEmpty ? "" : " ")+word
        }
        if !line.isEmpty {lines.append(line)}
        return lines
    }
    private static func text(_ value: String,at point:CGPoint,width:CGFloat,size:CGFloat,options o:KiyiMatrixOptions,color:NSColor,ctx:CGContext,phase:Double,forceSystem:Bool=false) {
        guard width > 0 else {return}
        let upper=value.uppercased(with:Locale(identifier:"tr_TR"))
        let rasterScale = max(0.01,abs(ctx.ctm.a))
        let cell = max(1,(size/9 * rasterScale).rounded()) / rasterScale
        let font=NSFont(name:o.font,size:size) ?? NSFont.monospacedSystemFont(ofSize:size,weight:.medium)
        let pixel = o.font == "pixel" && !forceSystem
        let measured = pixel ? CGFloat(upper.count)*cell*6 : (upper as NSString).size(withAttributes:[.font:font]).width
        let overflow = max(0,measured-width)
        let cycle = overflow / 18 + 4
        let t = phase.truncatingRemainder(dividingBy:max(1,cycle))
        let scroll = overflow > 0 ? min(overflow,max(0,t-2)*18) : 0
        ctx.saveGState();ctx.clip(to:CGRect(x:point.x,y:point.y,width:width,height:max(size*1.55,cell*11)))
        if pixel {
            ctx.setFillColor(color.cgColor)
            for (index,ch) in upper.enumerated() {
                for (y,bits) in KiyiPixelAlphabet.glyph(ch).enumerated() {
                    for x in 0..<5 where (bits & (1 << (4-x))) != 0 {
                        ctx.fill(CGRect(x:(point.x * rasterScale).rounded()/rasterScale+CGFloat(index*6+x)*cell-(scroll * rasterScale).rounded()/rasterScale,y:(point.y * rasterScale).rounded()/rasterScale+CGFloat(y)*cell,width:cell,height:cell))
                    }
                }
            }
        } else {
            (upper as NSString).draw(at:CGPoint(x:point.x-scroll,y:point.y),withAttributes:[.font:font,.foregroundColor:color])
        }
        ctx.restoreGState()
    }
}

struct KiyiMatrixDisplay: NSViewRepresentable {
    var track: KiyiMatrixTrack
    var options: KiyiMatrixOptions
    var lyrics: Bool
    var artwork: Bool
    var phase: Double
    var onSeek: ((Double)->Void)? = nil
    func makeNSView(context:Context)->KiyiMatrixSurface {KiyiMatrixSurface()}
    func updateNSView(_ view:KiyiMatrixSurface,context:Context) {
        view.track=track;view.options=options;view.lyrics=lyrics;view.artwork=artwork;view.phase=phase;view.onSeek=onSeek;view.needsDisplay=true
        view.window?.invalidateCursorRects(for:view)
        view.setAccessibilityLabel(track.title+", "+track.artist)
    }
}
final class KiyiMatrixSurface:NSView {
    var track=KiyiMatrixTrack(title:"",artist:"",elapsed:0,duration:0,playing:false)
    var options=KiyiMatrixOptions()
    var lyrics=false,artwork=true
    var phase=0.0
    override var isFlipped:Bool {true}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    var onSeek: ((Double)->Void)?
    private var seekingTrack: String?
    private var progressArea:CGRect {KiyiMatrixRenderer.progressRect(size:bounds.size,lyrics:lyrics,artwork:artwork)}
    override func hitTest(_ point:NSPoint)->NSView? {
        guard onSeek != nil, track.duration.isFinite, track.duration > 0 else {return nil}
        return progressArea.insetBy(dx:0,dy:-10).contains(convert(point,from:superview)) ? self : nil
    }
    override func resetCursorRects() { if onSeek != nil {addCursorRect(progressArea.insetBy(dx:0,dy:-10),cursor:.pointingHand)} }
    override func mouseDown(with event:NSEvent) {seekingTrack=track.title+"\u{1f}"+track.artist}
    override func mouseUp(with event:NSEvent) {
        defer {seekingTrack=nil}
        guard seekingTrack == track.title+"\u{1f}"+track.artist, track.duration.isFinite,track.duration>0 else {return}
        let point=convert(event.locationInWindow,from:nil)
        onSeek?(min(1,max(0,(point.x-progressArea.minX)/progressArea.width))*track.duration)
    }
    override func draw(_ dirtyRect:NSRect) {
        guard let ctx=NSGraphicsContext.current?.cgContext else{return}
        KiyiMatrixRenderer.draw(in:ctx,size:bounds.size,track:track,options:options,showLyrics:lyrics,showArtwork:artwork,phase:phase)
    }
}
