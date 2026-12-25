import AppKit
import Combine
import Defaults
import ScreenSaver

@MainActor final class KiyiMatrixFeed: ObservableObject {
    static let shared=KiyiMatrixFeed()
    @Published private(set) var saverActive=false
    private(set) var snapshot:KiyiMatrixSnapshot?
    private(set) var artwork:NSImage?
    private weak var music:MusicManager?
    private var subscriptions=Set<AnyCancellable>()
    private var timer:Timer?
    private var lastWrite=Date.distantPast
    private var artID:ObjectIdentifier?
    private var artVisible=false
    private var artRevision=""
    private var pendingData:Data?
    private var pendingArtwork:Data?
    private var dirty=false
    private var artworkDirty=false
    private var revisionNumber=0
    private var bridgeBusy=false
    private var lastRuntimePing=Date.distantPast
    private init() {}
    func start(music:MusicManager) {
        guard self.music == nil else {return}
        self.music=music
        music.objectWillChange.debounce(for:.milliseconds(180),scheduler:DispatchQueue.main).sink { [weak self] _ in self?.write() }.store(in:&subscriptions)
        Defaults.publisher(keys:.kiyiMatrixSaverLyrics,.kiyiMatrixFeedEnabled,.kiyiMatrixFont,.kiyiMatrixTextSize,.kiyiMatrixDotPitch,.kiyiMatrixGlow,.kiyiMatrixTextColor,.kiyiMatrixAccentColor,.kiyiMatrixColorArtwork,.kiyiMatrixLyricLines,.kiyiLanguage,options:[])
            .receive(on:DispatchQueue.main).sink { [weak self] in self?.write() }.store(in:&subscriptions)
        DistributedNotificationCenter.default().publisher(for:KiyiMatrixModule.runtimeNotification,object:KiyiMatrixModule.identifier as NSString)
            .receive(on:DispatchQueue.main).sink { [weak self] _ in self?.lastRuntimePing=Date();self?.checkRuntime() }.store(in:&subscriptions)
        timer=Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else {return}
                self.checkRuntime()
                if Date().timeIntervalSince(self.lastWrite)>=5 {self.write()}
            }
        }
        write();checkRuntime()
    }
    private func checkRuntime() {
        let age=Date().timeIntervalSince(lastRuntimePing)
        let active=age>=0 && age<4
        if active != saverActive {saverActive=active}
        guard dirty,!bridgeBusy else {return}
        bridgeBusy=true
        let revision=revisionNumber
        let data=pendingData,art=pendingArtwork,writing=dirty,artChanged=artworkDirty
        Task { [weak self] in
            let success=await XPCHelperClient.shared.matrixScreenSaver(snapshot:data,artwork:art,write:writing,artworkChanged:artChanged)
            guard let self else {return}
            self.bridgeBusy=false
            if success>0 && self.revisionNumber==revision {self.dirty=false;self.artworkDirty=false}
        }
    }
    private func write() {
        guard let music else {return}
        lastWrite=Date()
        guard Defaults[.kiyiMatrixFeedEnabled] else {
            pendingData=nil;pendingArtwork=nil;dirty=true;artworkDirty=true;revisionNumber+=1
            snapshot=nil;artwork=nil;artID=nil;checkRuntime();return
        }
        let visible=music.hasLockTrack && !music.usingAppIconForArtwork
        let nextID=ObjectIdentifier(music.albumArt)
        if nextID != artID || visible != artVisible {
            artID=nextID;artVisible=visible;artRevision=UUID().uuidString
            artwork=visible ? music.albumArt : nil
            pendingArtwork=artwork.flatMap(Self.jpeg);artworkDirty=true
        }
        func finite(_ n:Double)->Double {n.isFinite ? n : 0}
        let language=Defaults[.kiyiLanguage]
        let value=KiyiMatrixSnapshot(updatedAt:lastWrite.timeIntervalSince1970,
            title:music.hasLockTrack ? String(music.songTitle.prefix(500)) : KiyiL("Müzik bekleniyor"),artist:music.hasLockTrack ? String(music.artistName.prefix(500)) : "",
            elapsed:finite(music.elapsedTime),duration:finite(music.songDuration),timestamp:finite(music.timestampDate.timeIntervalSince1970),rate:finite(music.playbackRate),playing:music.isPlaying,
            lyrics:Array(music.syncedLyrics.prefix(200)).filter{$0.time.isFinite}.map{.init(time:$0.time,text:String($0.text.prefix(180)))},plainLyrics:String(music.currentLyrics.prefix(10_000)),loading:music.isFetchingLyrics,showLyrics:Defaults[.kiyiMatrixSaverLyrics],artworkRevision:artRevision,
            font:Defaults[.kiyiMatrixFont],textSize:finite(Defaults[.kiyiMatrixTextSize]),dotPitch:finite(Defaults[.kiyiMatrixDotPitch]),glow:finite(Defaults[.kiyiMatrixGlow]),textColor:Defaults[.kiyiMatrixTextColor],accentColor:Defaults[.kiyiMatrixAccentColor],colorArtwork:Defaults[.kiyiMatrixColorArtwork],lyricLines:Defaults[.kiyiMatrixLyricLines],language:language)
        guard let data=try? JSONEncoder().encode(value),data.count<=256_000 else {return}
        snapshot=value
        pendingData=data;dirty=true;revisionNumber+=1
        // Include artwork in periodic refreshes too, recovering after helper restarts.
        artworkDirty=true
        checkRuntime()
    }
    private static func jpeg(_ image:NSImage)->Data? {
        guard image.size.width>0,image.size.height>0 else {return nil}
        let scale=min(1,384/max(image.size.width,image.size.height))
        guard let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:max(1,Int(image.size.width*scale)),pixelsHigh:max(1,Int(image.size.height*scale)),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),let context=NSGraphicsContext(bitmapImageRep:bitmap) else {return nil}
        NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=context
        image.draw(in:NSRect(x:0,y:0,width:bitmap.pixelsWide,height:bitmap.pixelsHigh))
        NSGraphicsContext.restoreGraphicsState()
        guard let data=bitmap.representation(using:.jpeg,properties:[.compressionFactor:0.7]),data.count<=300_000 else {return nil}
        return data
    }
}
