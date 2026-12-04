import AppKit
import SwiftUI

private final class Frames {
    var views: [String: NSView] = [:]
}
private struct Probe: NSViewRepresentable {
    let name: String
    let frames: Frames
    func makeNSView(context: Context) -> NSView {
        let view = NSView(); frames.views[name] = view; return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}
private struct Fixture: View {
    let width: CGFloat
    let height: CGFloat
    let cover: CGFloat
    let right: Bool
    let frames: Frames
    var body: some View {
        KiyiFlowPlayerLayout(coverSize: cover, coverOnRight: right) {
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(colors: [.teal, .indigo, .black], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Image(systemName: "music.note").font(.system(size: 38)).foregroundStyle(.white))
                .background(Probe(name: "art", frames: frames))
        } info: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Geceye Kıyı").font(.system(size: 17, weight: .semibold)).lineLimit(1)
                Text("Müzik önizlemesi").font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading).background(Probe(name: "info", frames: frames))
        } progress: {
            VStack(spacing: 7) {
                GeometryReader { geo in
                    Capsule().fill(.white.opacity(0.15))
                        .overlay(alignment: .leading) { Capsule().fill(.teal.opacity(0.85)).frame(width: geo.size.width * 0.42) }
                }.frame(height: 5)
                HStack { Text("0:51"); Spacer(); Text("3:12") }.font(.system(size: 10).monospacedDigit()).foregroundStyle(.secondary)
            }.background(Probe(name: "progress", frames: frames))
        } controls: {
            HStack {
                ForEach(["shuffle", "backward.fill", "pause.fill", "forward.fill", "heart"], id: \.self) { symbol in
                    Image(systemName: symbol).font(.system(size: symbol == "pause.fill" ? 25 : 17)).frame(maxWidth: .infinity)
                }
            }.background(Probe(name: "controls", frames: frames))
        }
        .padding(18).frame(width: width, height: height)
        .foregroundStyle(.white).background(Color.black)
        .clipShape(RoundedRectangle(cornerRadius: 24)).environment(\.colorScheme, .dark)
    }
}

@main struct DesignLayoutChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        var cases = 0
        for size in [CGSize(width: 300, height: 205), CGSize(width: 540, height: 205), CGSize(width: 640, height: 220), CGSize(width: 840, height: 285)] {
            for cover: CGFloat in [100, 176, 240] {
                for right in [false, true] {
                    let frames = Frames()
                    let hosting = NSHostingView(rootView: Fixture(width: size.width, height: size.height, cover: cover, right: right, frames: frames))
                    let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -10000, y: -10000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
                    window.isReleasedWhenClosed = false; window.contentView = hosting
                    window.orderFrontRegardless(); hosting.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.04))
                    let rects = frames.views.mapValues { $0.convert($0.bounds, to: hosting) }
                    precondition(rects.count == 4)
                    for (name, rect) in rects {
                        precondition(hosting.bounds.insetBy(dx: -1, dy: -1).contains(rect), "Overflow: \(size), \(name), \(rect)")
                    }
                    for name in ["info", "progress", "controls"] {
                        precondition(!rects["art"]!.intersects(rects[name]!), "Artwork overlap: \(size), \(name)")
                    }
                    precondition(!rects["progress"]!.intersects(rects["controls"]!))
                    if size.width == 640, cover == 176, !right, CommandLine.arguments.count > 1,
                       let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
                        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
                        try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
                    }
                    window.close(); cases += 1
                }
            }
        }
        print("PASS: \(cases) actual SwiftUI Flow layouts, compact/sidebar fallback, both artwork sides, cover sizes and no overlap/overflow")
    }
}
