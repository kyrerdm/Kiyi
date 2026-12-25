import SwiftUI
import Defaults

struct KiyiMatrixSaverSettings:View {
    @Default(.kiyiMatrixFeedEnabled) private var enabled
    @State private var error=false
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Toggle("Matris'e müzik bilgisi gönder",isOn:$enabled)
            Text("Matris, ekranın tamamını kaplayan ayrı bir macOS ekran koruyucusudur. Canlı müzik ve sözler için Kıyı açık kalmalıdır.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Button("Matris'i yükle / güncelle") {
                guard let url=Bundle.main.url(forResource:"Kıyı Matris",withExtension:"saver") else {error=true;return}
                error = !NSWorkspace.shared.open(url)
            }.buttonStyle(.borderedProminent)
            Button("macOS ekran koruyucu ayarlarını aç") {
                let pane:String
                if #available(macOS 26,*) {pane="com.apple.Wallpaper-Settings.extension"}
                else {pane="com.apple.ScreenSaver-Settings.extension"}
                if let url=URL(string:"x-apple.systempreferences:\(pane)") {NSWorkspace.shared.open(url)}
            }.buttonStyle(.bordered)
            Button("Tam ekran önizle") {KiyiMatrixPreview.shared.show()}.buttonStyle(.bordered)
            Text("Yükledikten sonra macOS ayarlarında Kıyı Matris'i seç. Fare veya klavye hareketi macOS'in kilit açma ekranına döner; sistem saati ve kimlik doğrulama macOS'e aittir.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            if error {Text("Matris bileşeni açılamadı. Tam kurulum paketini kullan.").foregroundStyle(.red)}
        }
    }
}

@MainActor private final class KiyiMatrixPreview:NSObject,NSWindowDelegate {
    static let shared=KiyiMatrixPreview()
    private var window:NSWindow?
    func show() {
        if let window {window.makeKeyAndOrderFront(nil);return}
        guard let screen=NSScreen.main else {return}
        let panel=KiyiMatrixPreviewWindow(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
        panel.isReleasedWhenClosed=false;panel.delegate=self;panel.level = .floating
        panel.backgroundColor = .black;panel.isOpaque=true
        panel.contentView=KiyiMatrixPreviewView(frame:NSRect(origin:.zero,size:screen.frame.size))
        window=panel;panel.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    func windowWillClose(_ notification:Notification) {window=nil}
}
private final class KiyiMatrixPreviewWindow:NSWindow {
    override var canBecomeKey:Bool {true}
    override func keyDown(with event:NSEvent) {if event.keyCode==53 {close()}}
}
private final class KiyiMatrixPreviewView:NSView {
    private var timer:Timer?
    override var isFlipped:Bool {true}
    override func viewDidMoveToWindow() {
        timer?.invalidate();timer=nil
        if window != nil {
            timer=Timer.scheduledTimer(withTimeInterval:0.2,repeats:true) { [weak self] _ in self?.needsDisplay=true }
        }
    }
    deinit {timer?.invalidate()}
    override func mouseDown(with event:NSEvent) {window?.close()}
    override func draw(_ rect:NSRect) {
        guard let context=NSGraphicsContext.current?.cgContext else {return}
        let feed=KiyiMatrixFeed.shared
        KiyiMatrixFullScreen.draw(in:context,bounds:bounds,snapshot:feed.snapshot,artwork:feed.artwork,at:Date(),reduceMotion:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        let label=KiyiL("Önizleme · Kapatmak için tıkla veya Esc'ye bas")
        (label as NSString).draw(at:NSPoint(x:24,y:24),withAttributes:[.font:NSFont.systemFont(ofSize:14),.foregroundColor:NSColor.lightGray])
    }
}
