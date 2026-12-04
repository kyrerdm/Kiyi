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
    var body: some View {
        KiyiLockPlayerLayout(title: "Geceye Kıyı · Musik am Meer", artist: "kyrerdm · Sanatçı / Artist", expanded: expanded,
            showArtwork: true, width: geometry.cardWidth, coverSize: geometry.cover, darkness: 0) { size in
                LinearGradient(colors: [.orange, .pink, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .frame(width:size,height:size).overlay(Image(systemName:"music.note").font(.system(size:40)))
                    .background(Probe(key:"cover",probes:probes))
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
                Text("100% · AirPods").font(.system(size:11)).frame(height:12)
            }
            .frame(width:geometry.frame.width,height:geometry.frame.height)
            .background(light ? Color.white : Color.black).environment(\.colorScheme,.dark)
    }
}
@main struct LockPlayerChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        if CommandLine.arguments.contains("--show") {
            NSApplication.shared.setActivationPolicy(.accessory)
            let probes=Probes()
            let g=KiyiLockGeometry(screen:CGRect(x:0,y:0,width:1390,height:860),width:360,requestedCover:280,glass:true,expanded:true,artwork:true,lyrics:false,status:true,clock:false,offset:0)
            let window=NSWindow(contentRect:CGRect(x:0,y:0,width:g.frame.width,height:g.frame.height),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            window.title="Kıyı · Oynatıcı görsel kontrolü"; window.isReleasedWhenClosed=false
            kiyiInstallLockContent(Player(geometry:g,expanded:true,light:true,probes:probes),in:window)
            window.center();window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate(ignoringOtherApps:true)
            NSApplication.shared.run()
            return
        }
        var count = 0
        for screen in [CGSize(width:1024,height:650),CGSize(width:1390,height:860),CGSize(width:1920,height:1080)] {
            for clock in [false,true] { for expanded in [false,true] { for width:CGFloat in [300,320,480] {
                let g = KiyiLockGeometry(screen:CGRect(origin:.zero,size:screen),width:width,requestedCover:280,glass:true,
                    expanded:expanded,artwork:true,lyrics:false,status:true,clock:clock,offset:160)
                precondition(g.frame.minY >= screen.height * 0.18 - 1)
                precondition(g.frame.maxY <= screen.height * (clock ? 0.66 : 0.78) + 1)
                let probes=Probes()
                let window=NSPanel(contentRect:CGRect(x:-10000,y:-10000,width:g.frame.width,height:g.frame.height),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
                window.isReleasedWhenClosed=false
                precondition(window.contentView != nil, "Exercise NSPanel's existing plain content view")
                let host=kiyiInstallLockContent(Player(geometry:g,expanded:expanded,light:count % 2 == 0,probes:probes),in:window)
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
            } } }
        }
        print("PASS: \(count) actual glass player layouts; controls remain 44 points, artwork yields, no clipping; clock host replaces pre-existing NSPanel content")
    }
}
