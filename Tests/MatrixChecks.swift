import AppKit
import ScreenSaver

@main struct MatrixChecks {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let out=URL(fileURLWithPath:CommandLine.arguments.dropFirst().first ?? "/tmp/kiyi-matrix-checks")
        try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
        var snapshot=KiyiMatrixSnapshot(updatedAt:1000,title:"GECEYE KIYI",artist:"KIYI",elapsed:24,duration:148,timestamp:1000,rate:1,playing:true,
            lyrics:[.init(time:0,text:"GECE UZUN, ŞEHİR SESSİZ"),.init(time:10,text:"KIYIDA BİR IŞIK YANAR"),.init(time:20,text:"GÖKYÜZÜ YAVAŞÇA AYDINLANIR"),.init(time:30,text:"WEITER GEHT DIE REISE")],plainLyrics:"",loading:false,showLyrics:false,artworkRevision:"test",font:"pixel",textSize:27,dotPitch:3.5,glow:0.25,textColor:"FFF0E3",accentColor:"26FF6E",colorArtwork:false,lyricLines:3,language:"tr")
        precondition(snapshot.isFresh(at:Date(timeIntervalSince1970:1017)))
        precondition(!snapshot.isFresh(at:Date(timeIntervalSince1970:1018)))
        precondition(!snapshot.isFresh(at:Date(timeIntervalSince1970:994)))
        precondition(snapshot.track(at:Date(timeIntervalSince1970:1004),artwork:nil).elapsed==28)
        snapshot.playing=false
        precondition(snapshot.track(at:Date(timeIntervalSince1970:1004),artwork:nil).elapsed==24)
        snapshot.playing=true
        let encoded=try JSONEncoder().encode(snapshot)
        precondition(KiyiMatrixSnapshot.decode(encoded)?.title==snapshot.title)
        precondition(KiyiMatrixSnapshot.decode(Data(repeating:32,count:256001))==nil)
        precondition(KiyiMatrixSnapshot.decode(Data("invalid".utf8))==nil)
        var unsupported=snapshot;unsupported.version=2
        precondition(!unsupported.isFresh(at:Date(timeIntervalSince1970:1000)))
        var invalid=snapshot;invalid.textSize = .nan;invalid.dotPitch = .infinity;invalid.glow = -1
        precondition(invalid.options.textSize==27 && invalid.options.dotPitch==3.5 && invalid.options.glow==0)
        invalid.elapsed = .nan;invalid.duration = .infinity
        precondition(invalid.track(at:Date(),artwork:nil).elapsed==0)
        for language in ["tr","en","de"] {precondition(!KiyiMatrixSnapshot.message("open",language:language).isEmpty)}
        for ch:Character in "ÇĞİÖŞÜÄ" {precondition(KiyiPixelAlphabet.glyph(ch) != KiyiPixelAlphabet.glyph("?"))}
        let lines=snapshot.lyrics.map{(time:$0.time,text:$0.text)}
        precondition(KiyiMatrixLyrics.window(lines,elapsed:-1,count:3).allSatisfy{!$0.active})
        precondition(KiyiMatrixLyrics.window(lines,elapsed:24,count:3).first(where:{$0.active})?.text==lines[2].text)
        let art=NSImage(size:NSSize(width:240,height:240),flipped:true) {rect in
            NSColor.gray.setFill();rect.fill();NSColor.white.setFill();NSBezierPath(ovalIn:rect.insetBy(dx:40,dy:40)).fill();return true
        }
        var rendered=0
        for (name,w,h) in [("wide",1440,900),("hd",1920,1080),("ultrawide",2560,1080),("portrait",900,1440)] {
            for lyrics in [false,true] {
                snapshot.showLyrics=lyrics
                let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
                let graphics=NSGraphicsContext(bitmapImageRep:bitmap)!
                NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=graphics
                let ctx=graphics.cgContext
                ctx.translateBy(x:0,y:CGFloat(h));ctx.scaleBy(x:1,y:-1)
                KiyiMatrixFullScreen.draw(in:ctx,bounds:CGRect(x:0,y:0,width:w,height:h),snapshot:snapshot,artwork:art,at:Date(timeIntervalSince1970:1000),reduceMotion:true)
                NSGraphicsContext.restoreGraphicsState()
                // Full-screen surface must be opaque at every corner, not a floating player card.
                for (x,y) in [(0,0),(w-1,0),(0,h-1),(w-1,h-1)] {precondition(bitmap.colorAt(x:x,y:y)!.alphaComponent>0.99)}
                try bitmap.representation(using:.png,properties:[:])!.write(to:out.appendingPathComponent("\(name)-\(lyrics ? "lyrics" : "art").png"))
                rendered+=1
            }
        }
        let saver=KiyiMatrisScreenSaverView(frame:NSRect(x:0,y:0,width:640,height:400),isPreview:true)!
        precondition(saver.isPreview && saver.animationTimeInterval==0.2)
        saver.startAnimation();saver.animateOneFrame();saver.stopAnimation()
        print("PASS: full-screen renders (\(rendered)), snapshot freshness/limits, playback timing, lyrics, tr/de glyphs and actual ScreenSaverView preview lifecycle")
    }
}
