import AppKit
import SwiftUI
private struct MatrixPreview: View {
    @State private var lyrics=false
    @State private var font="pixel"
    @State private var size=27.0
    private let lines:[(time:Double,text:String)] = [(0,"GECE UZUN, ŞEHİR SESSİZ"),(10,"KIYIDA BİR IŞIK YANAR"),(20,"GÖKYÜZÜ YAVAŞÇA AYDINLANIR"),(30,"MÜZİK BİZİ BULUR"),(40,"WEITER GEHT DIE REISE")]
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Matris · Tasarım önizlemesi").font(.headline)
                Spacer()
                Button("Önizlemeyi kapat") {NSApplication.shared.terminate(nil)}
            }
            HStack {
                Toggle("Sözler",isOn:$lyrics)
                Picker("Font",selection:$font) {Text("Piksel").tag("pixel");Text("Menlo").tag("Menlo-Bold");Text("Helvetica Neue").tag("HelveticaNeue-Medium")}.frame(width:230)
                Slider(value:$size,in:18...40).frame(width:160)
            }
            KiyiMatrixDisplay(track:KiyiMatrixTrack(title:"GECEYE KIYI",artist:"KIYI",elapsed:24,duration:148,playing:true,lyrics:lines),
                              options:KiyiMatrixOptions(font:font,textSize:size),lyrics:lyrics,artwork:true,phase:0)
                .clipShape(RoundedRectangle(cornerRadius:20)).frame(height:lyrics ? 390 : 290)
            Spacer(minLength:0)
            Text("Örnek içerik · Gerçek Spotify oturumu veya kilit ekranı değildir.").font(.caption).foregroundStyle(.secondary)
        }.padding(24).frame(width:860,height:550).background(Color(nsColor:.windowBackgroundColor))
    }
}
@main struct MatrixChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        if CommandLine.arguments.contains("--show") {
            NSApplication.shared.setActivationPolicy(.accessory)
            let window=NSWindow(contentRect:CGRect(x:0,y:0,width:860,height:550),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            window.title="Kıyı · Matris önizlemesi";window.isReleasedWhenClosed=false
            kiyiInstallLockContent(MatrixPreview(),in:window);window.center();window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate(ignoringOtherApps:true);NSApplication.shared.run();return
        }
        let lines:[(time:Double,text:String)] = [(0,"GECE UZUN, ŞEHİR SESSİZ"),(10,"KIYIDA BİR IŞIK YANAR"),(20,"GÖKYÜZÜ YAVAŞÇA AYDINLANIR"),(30,"MÜZİK BİZİ BULUR"),(40,"WEITER GEHT DIE REISE")]
        precondition(KiyiMatrixLyrics.window(lines,elapsed:-1,count:3).allSatisfy{!$0.active})
        precondition(KiyiMatrixLyrics.window(lines,elapsed:24,count:3).first(where:{$0.active})?.text == lines[2].text)
        precondition(KiyiMatrixLyrics.window(lines,elapsed:400,count:5).filter{$0.active}.count == 1)
        for ch:Character in "ÇĞİÖŞÜÄ" { precondition(KiyiPixelAlphabet.glyph(ch) != KiyiPixelAlphabet.glyph("?")) }
        precondition(KiyiPixelAlphabet.glyph("I") != KiyiPixelAlphabet.glyph("İ"))
        precondition(KiyiMatrixRenderer.time(.nan)=="0:00")
        let image=NSImage(size:NSSize(width:180,height:180),flipped:false) { r in
            NSGradient(colors:[.systemPink,.systemBlue])!.draw(in:r,angle:60)
            NSColor.black.setFill();NSBezierPath(ovalIn:NSRect(x:48,y:65,width:82,height:95)).fill()
            NSColor(white:0.15,alpha:1).setFill();NSBezierPath(roundedRect:NSRect(x:20,y:-10,width:140,height:110),xRadius:60,yRadius:60).fill()
            return true
        }
        let seekWindow=NSWindow(contentRect:CGRect(x:0,y:0,width:760,height:274),styleMask:[.borderless],backing:.buffered,defer:false)
        seekWindow.isReleasedWhenClosed=false
        let surface=KiyiMatrixSurface(frame:CGRect(x:0,y:0,width:760,height:274))
        seekWindow.contentView=surface
        surface.track=KiyiMatrixTrack(title:"A",artist:"B",elapsed:10,duration:200,playing:true)
        var sought:Double?=nil;surface.onSeek={sought=$0}
        let area=KiyiMatrixRenderer.progressRect(size:surface.bounds.size,lyrics:false,artwork:true)
        let point=CGPoint(x:area.midX,y:area.midY)
        precondition(surface.hitTest(surface.convert(point,to:surface.superview)) === surface)
        precondition(surface.hitTest(surface.convert(CGPoint(x:30,y:30),to:surface.superview)) == nil)
        let location=surface.convert(point,to:nil)
        let down=NSEvent.mouseEvent(with:.leftMouseDown,location:location,modifierFlags:[],timestamp:0,windowNumber:seekWindow.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
        let up=NSEvent.mouseEvent(with:.leftMouseUp,location:location,modifierFlags:[],timestamp:0.1,windowNumber:seekWindow.windowNumber,context:nil,eventNumber:2,clickCount:1,pressure:0)!
        surface.mouseDown(with:down);surface.mouseUp(with:up);precondition(sought==100)
        sought=nil;surface.mouseDown(with:down);surface.track.title="C";surface.mouseUp(with:up);precondition(sought==nil)
        seekWindow.close()
        var count=0
        for screen in [CGSize(width:1024,height:650),CGSize(width:1512,height:982)] {
            for lyrics in [false,true] { for width:CGFloat in [520,760,1000] { for factor:CGFloat in [0.8,1.3] {
                let g=KiyiMatrixGeometry(screen:CGRect(origin:.zero,size:screen),width:width,lyrics:lyrics,offset:160,heightFactor:factor)
                precondition(g.frame.minY >= screen.height*0.26-1)
                precondition(g.frame.maxY <= screen.height*0.72+1)
                precondition(g.frame.minX>=0 && g.frame.maxX<=screen.width)
                for font in ["pixel","Menlo-Bold","HelveticaNeue-Medium"] {
                    let options=KiyiMatrixOptions(font:font,textSize:27,dotPitch:3.5)
                    let track=KiyiMatrixTrack(title:"GECEYE KIYI",artist:"KIYI",artwork:image,elapsed:24,duration:148,playing:true,lyrics:lines,emptyLyrics:"SÖZ BULUNAMADI")
                    let view=KiyiMatrixDisplay(track:track,options:options,lyrics:lyrics,artwork:true,phase:1.5)
                    let w=NSPanel(contentRect:CGRect(origin:CGPoint(x:-10000,y:-10000),size:g.frame.size),styleMask:[.borderless],backing:.buffered,defer:false)
                    w.isReleasedWhenClosed=false
                    let host=kiyiInstallLockContent(view,in:w)
                    w.orderFrontRegardless();host.layoutSubtreeIfNeeded();RunLoop.main.run(until:Date().addingTimeInterval(0.02))
                    if screen.height==982 && width==760 && factor==1.3 && CommandLine.arguments.count>1, let bitmap=host.bitmapImageRepForCachingDisplay(in:host.bounds) {
                        host.cacheDisplay(in:host.bounds,to:bitmap)
                        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]+"-"+font+(lyrics ? "-lyrics" : "-normal")+".png"))
                    }
                    w.close();count += 1
                }
            } } }
        }
        print("PASS: \(count) actual Matrix panels; native clock/authentication regions, bitmap fonts/diacritics, lyric timing, seek hit area and stale-track mouse-up guard")
    }
}
