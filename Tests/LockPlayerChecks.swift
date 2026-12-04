import AppKit
import SwiftUI
private final class Probes { var views: [String:NSView] = [:] }
private struct Probe: NSViewRepresentable {
    let key: String; let probes: Probes
    func makeNSView(context: Context) -> NSView { let v = NSView(); probes.views[key] = v; return v }
    func updateNSView(_ view: NSView, context: Context) {}
}
private struct Player: View {
    let geometry: KiyiLockGeometry
    let expanded: Bool
    let light: Bool
    let probes: Probes
    var thumbnail: CGFloat = 84
    var isolated = true
    var onArtwork: () -> Void = {}
    var body: some View {
        KiyiLockPlayerLayout(title: "Geceye Kıyı · Musik am Meer", artist: "kyrerdm · Sanatçı / Artist", expanded: expanded,
            showArtwork: true, width: geometry.cardWidth, coverSize: geometry.cover, darkness: 0, thumbnailSize: thumbnail) { size in
                Button(action:onArtwork) {
                    LinearGradient(colors: [.orange, .pink, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .frame(width:size,height:size).overlay(Image(systemName:"music.note").font(.system(size:20)))
                }.buttonStyle(.plain).background(Probe(key:"cover",probes:probes))
            } spectrum: { Image(systemName:"waveform") } progress: {
                HStack { Text("0:38"); Capsule().fill(.white.opacity(0.28)).frame(height:4);Text("−5:00") }
                    .font(.system(size:11).monospacedDigit()).background(Probe(key:"progress",probes:probes))
            } controls: {
                HStack(spacing:0) {
                    ForEach(["heart","backward.fill","pause.fill","forward.fill","airplay.audio"],id:\.self) { name in
                        Button {} label: {Image(systemName:name).frame(maxWidth:.infinity,minHeight:44)}.buttonStyle(.plain)
                    }
                }.background(Probe(key:"controls",probes:probes))
            } lyrics: { EmptyView() } status: {
                EmptyView()
            }
            .frame(width:geometry.frame.width,height:geometry.frame.height)
            .background(isolated ? (light ? Color.white : Color.black) : Color.clear).environment(\.colorScheme,.dark)
    }
}
private struct LockScene: View {
    let wallpaper: NSImage?
    @State private var ambient=false
    private let clockStyle="glass"
    private let probes=Probes()
    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let wallpaper, !ambient {
                    Image(nsImage:wallpaper).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped()
                } else {
                    LinearGradient(colors:ambient ? [.indigo,.pink.opacity(0.65),.orange.opacity(0.75)] : [.black,.cyan.opacity(0.6),.indigo],startPoint:.topLeading,endPoint:.bottomTrailing)
                }
                KiyiLockClockFace(date:Date(),style:clockStyle,size:96,tint:Color(red:0.65,green:0.85,blue:0.95),locale:Locale(identifier:"tr"))
                    .frame(width:600,height:180).position(x:geo.size.width/2,y:120)
                let g=KiyiLockGeometry(screen:CGRect(origin:.zero,size:geo.size),width:360,requestedCover:280,glass:true,expanded:ambient,artwork:true,lyrics:false,status:false,clock:true,offset:0)
                Player(geometry:g,expanded:ambient,light:false,probes:probes,isolated:false,onArtwork:{withAnimation(.easeInOut(duration:0.25)){ambient.toggle()}})
                    .position(x:g.frame.midX,y:geo.size.height-g.frame.midY)
                VStack {
                    HStack {
                        Spacer()
                        Button("Önizlemeyi kapat"){NSApplication.shared.terminate(nil)}
                    }.padding(14)
                    Spacer()
                    Text("Tasarım önizlemesi · Büyütmek veya küçültmek için kapağa tıkla").font(.system(size:11)).foregroundStyle(.white.opacity(0.8)).padding(18)
                }
            }
        }.environment(\.colorScheme,.dark)
    }
}
@main struct LockPlayerChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        if CommandLine.arguments.contains("--show") {
            NSApplication.shared.setActivationPolicy(.accessory)
            let window=NSWindow(contentRect:CGRect(x:0,y:0,width:920,height:680),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            window.title="Kıyı · Şeffaf kilit ekranı önizlemesi"; window.isReleasedWhenClosed=false
            let wallpaper = NSScreen.screens.first.flatMap { NSWorkspace.shared.desktopImageURL(for:$0) }.flatMap { NSImage(contentsOf:$0) }
            kiyiInstallLockContent(LockScene(wallpaper:wallpaper),in:window)
            window.center();window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate(ignoringOtherApps:true)
            NSApplication.shared.run()
            return
        }
        var count = 0
        for screen in [CGSize(width:1024,height:650),CGSize(width:1390,height:860),CGSize(width:1920,height:1080)] {
            for clock in [false,true] { for expanded in [false,true] { for width:CGFloat in [300,320,480] { for thumbnail:CGFloat in [64,84,112] { for offset:CGFloat in [0,160] {
                let g = KiyiLockGeometry(screen:CGRect(origin:.zero,size:screen),width:width,requestedCover:280,glass:true,
                    expanded:expanded,artwork:true,lyrics:false,status:true,clock:clock,offset:offset,thumbnail:thumbnail)
                precondition(g.frame.minY >= screen.height * 0.26 - 1, "Touch ID area must remain clear")
                precondition(g.frame.maxY <= screen.height * (clock ? 0.72 : 0.78) + 1)
                if expanded { precondition(g.cover > thumbnail, "Expanded artwork must visibly grow") }
                if !expanded && offset == 0 { precondition(abs(g.frame.midY - screen.height * 0.49) < 1) }
                let probes=Probes()
                let window=NSPanel(contentRect:CGRect(x:-10000,y:-10000,width:g.frame.width,height:g.frame.height),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
                window.isReleasedWhenClosed=false
                precondition(window.contentView != nil, "Exercise NSPanel's existing plain content view")
                let host=kiyiInstallLockContent(Player(geometry:g,expanded:expanded,light:count % 2 == 0,probes:probes,thumbnail:thumbnail),in:window)
                precondition(window.contentView === host)
                window.orderFrontRegardless(); host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until:Date().addingTimeInterval(0.04))
                let rects=probes.views.mapValues{$0.convert($0.bounds,to:host)}
                precondition(rects["controls"]!.height >= 43, "Controls must never scale with artwork")
                for (name,rect) in rects { precondition(host.bounds.insetBy(dx:-1,dy:-1).contains(rect),"Overflow \(screen) \(name) \(rect)") }
                precondition(!rects["progress"]!.intersects(rects["controls"]!))
                if expanded { precondition(rects["cover"]!.height > 0); precondition(!rects["cover"]!.intersects(rects["controls"]!)) }
                if screen.width==1390, width==320, !clock, CommandLine.arguments.count>1,
                   let bitmap=host.bitmapImageRepForCachingDisplay(in:host.bounds) {
                    host.cacheDisplay(in:host.bounds,to:bitmap)
                    try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]+(expanded ? "-expanded.png":"-compact.png")))
                }
                window.close();count += 1
            } } } } }
        }
        print("PASS: \(count) actual glass player layouts; controls remain 44 points, artwork yields, no clipping; clock host replaces pre-existing NSPanel content")
    }
}
