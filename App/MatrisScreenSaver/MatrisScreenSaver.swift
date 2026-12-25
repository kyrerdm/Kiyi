import AppKit
import ScreenSaver

@objc(KiyiMatrisScreenSaverView)
final class KiyiMatrisScreenSaverView: ScreenSaverView {
    private let moduleDefaults = KiyiMatrixModule.defaults()
    private var snapshot: KiyiMatrixSnapshot?
    private var artwork: NSImage?
    private var revision = ""
    private var lastRead = Date.distantPast
    private var lastData: Data?
    private var lastFresh = false
    private var observer:NSObjectProtocol?
    private var lastRequest=Date.distantPast
    private static var activeViews = Set<ObjectIdentifier>()

    override init?(frame:NSRect,isPreview:Bool) {
        super.init(frame:frame,isPreview:isPreview)
        animationTimeInterval = 0.2
        wantsLayer = true
        observeSnapshots()
    }
    required init?(coder:NSCoder) { super.init(coder:coder);animationTimeInterval=0.2;wantsLayer=true;observeSnapshots() }
    deinit {if let observer {DistributedNotificationCenter.default().removeObserver(observer)}}
    private func observeSnapshots() {
        observer=DistributedNotificationCenter.default().addObserver(forName:KiyiMatrixModule.snapshotNotification,object:KiyiMatrixModule.identifier,queue:.main) { [weak self] notification in
            // The unsandboxed Kıyı helper sends the payload. The saver only sends
            // notifications without userInfo, as required by App Sandbox.
            guard let self,self.isAnimating else {return}
            if notification.userInfo?["cleared"] as? Bool == true {
                self.snapshot=nil;self.artwork=nil;self.lastData=nil
                self.moduleDefaults?.removeObject(forKey:KiyiMatrixModule.snapshotKey)
                self.moduleDefaults?.removeObject(forKey:KiyiMatrixModule.artworkKey)
                self.moduleDefaults?.synchronize();self.needsDisplay=true;return
            }
            guard let data=notification.userInfo?["snapshot"] as? Data,
                  let value=KiyiMatrixSnapshot.decode(data),value.isFresh(at:Date()) else {return}
            if let current=self.snapshot,current.updatedAt>value.updatedAt {return}
            self.snapshot=value;self.lastData=data
            self.moduleDefaults?.set(data,forKey:KiyiMatrixModule.snapshotKey)
            if let bytes=notification.userInfo?["artwork"] as? Data,bytes.count<=300_000 {
                self.artwork=NSImage(data:bytes);self.moduleDefaults?.set(bytes,forKey:KiyiMatrixModule.artworkKey)
            } else {self.artwork=nil;self.moduleDefaults?.removeObject(forKey:KiyiMatrixModule.artworkKey)}
            self.revision=value.artworkRevision;self.moduleDefaults?.synchronize();self.needsDisplay=true
        }
    }
    private func requestSnapshot() {
        lastRequest=Date()
        DistributedNotificationCenter.default().postNotificationName(KiyiMatrixModule.requestNotification,object:KiyiMatrixModule.identifier,userInfo:nil,deliverImmediately:true)
    }
    override var isFlipped:Bool { true }
    override func startAnimation() {
        super.startAnimation()
        if !isPreview {
            Self.activeViews.insert(ObjectIdentifier(self))
            publishHeartbeat(active:true)
        }
        lastRead = .distantPast
        animateOneFrame()
        requestSnapshot()
    }
    override func stopAnimation() {
        super.stopAnimation()
        if !isPreview {
            Self.activeViews.remove(ObjectIdentifier(self))
            if Self.activeViews.isEmpty {publishHeartbeat(active:false)}
        }
    }
    private func publishHeartbeat(active:Bool) {
        moduleDefaults?.set(active ? Date().timeIntervalSince1970 : 0,forKey:KiyiMatrixModule.heartbeatKey)
        moduleDefaults?.synchronize()
        if active {DistributedNotificationCenter.default().postNotificationName(KiyiMatrixModule.runtimeNotification,object:KiyiMatrixModule.identifier,userInfo:nil,deliverImmediately:true)}
    }
    override func animateOneFrame() {
        let now=Date()
        if now.timeIntervalSince(lastRead)>=1 {
            lastRead=now
            moduleDefaults?.synchronize()
            let data=moduleDefaults?.data(forKey:KiyiMatrixModule.snapshotKey)
            if data != lastData {
                snapshot=KiyiMatrixSnapshot.decode(data);lastData=data;needsDisplay=true
            }
            let nextRevision=snapshot?.artworkRevision ?? ""
            if revision != nextRevision {
                revision=nextRevision
                let bytes=moduleDefaults?.data(forKey:KiyiMatrixModule.artworkKey)
                artwork=(bytes?.count ?? 0)<=300_000 ? bytes.flatMap(NSImage.init(data:)) : nil
            }
            let fresh=snapshot?.isFresh(at:now)==true
            if fresh != lastFresh {lastFresh=fresh;needsDisplay=true}
            if !isPreview {publishHeartbeat(active:true)}
            if !fresh && now.timeIntervalSince(lastRequest)>=5 {requestSnapshot()}
        }
        if lastFresh && snapshot?.playing == true && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {needsDisplay=true}
    }
    override func draw(_ rect:NSRect) {
        guard let context=NSGraphicsContext.current?.cgContext else {return}
        KiyiMatrixFullScreen.draw(in:context,bounds:bounds,snapshot:snapshot,artwork:artwork,at:Date(),reduceMotion:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }
}
