import AppKit
import ApplicationServices

final class KiyiKeyboardCleaningService {
    static let shared = KiyiKeyboardCleaningService()
    private(set) var active = false
    private(set) var remaining = 0
    private(set) var errorKey: String?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var timer: Timer?
    private var deadline: TimeInterval = 0
    private var observers: [NSObjectProtocol] = []
    static func blocks(_ type: CGEventType, mediaKey: Bool, now: TimeInterval, deadline: TimeInterval) -> Bool {
        guard now < deadline else { return false }
        return type == .keyDown || type == .keyUp || type == .flagsChanged || (type.rawValue == 14 && mediaKey)
    }

    private init() {
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.willSleepNotification,object:nil,queue:.main) { [weak self] _ in self?.stop() })
        observers.append(DistributedNotificationCenter.default().addObserver(forName:NSNotification.Name("com.apple.screenIsLocked"),object:nil,queue:.main) { [weak self] _ in self?.stop() })
        observers.append(NotificationCenter.default.addObserver(forName:NSApplication.willTerminateNotification,object:nil,queue:.main) { [weak self] _ in self?.stop() })
    }
    func status() -> Int {
        if active && (deadline <= ProcessInfo.processInfo.systemUptime || tap.map({!CGEvent.tapIsEnabled(tap:$0)}) == true) {stop()}
        if active {return max(0,Int(ceil(deadline-ProcessInfo.processInfo.systemUptime)))}
        return errorKey == nil ? 0 : (AXIsProcessTrusted() ? -2 : -1)
    }
    func start() {
        guard !active else {return}
        errorKey = nil
        guard AXIsProcessTrusted() else {
            errorKey = "Klavye temizleme için Erişilebilirlik izni gerekli."
            return
        }
        let types:[UInt32] = [CGEventType.keyDown.rawValue,CGEventType.keyUp.rawValue,CGEventType.flagsChanged.rawValue,14]
        let mask=types.reduce(CGEventMask(0)){$0 | (CGEventMask(1)<<$1)}
        let callback:CGEventTapCallBack = { _,type,event,info in
            guard let info else {return Unmanaged.passUnretained(event)}
            let cleaner=Unmanaged<KiyiKeyboardCleaningService>.fromOpaque(info).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                cleaner.deadline=0
                DispatchQueue.main.async {cleaner.stop()}
                return Unmanaged.passUnretained(event)
            }
            let media = type.rawValue == 14 && NSEvent(cgEvent:event)?.subtype.rawValue == 8
            return KiyiKeyboardCleaningService.blocks(type,mediaKey:media,now:ProcessInfo.processInfo.systemUptime,deadline:cleaner.deadline) ? nil : Unmanaged.passUnretained(event)
        }
        // HID first, with session fallback where HID taps are unavailable.
        tap = CGEvent.tapCreate(tap:.cghidEventTap,place:.headInsertEventTap,options:.defaultTap,eventsOfInterest:mask,callback:callback,userInfo:Unmanaged.passUnretained(self).toOpaque())
            ?? CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,options:.defaultTap,eventsOfInterest:mask,callback:callback,userInfo:Unmanaged.passUnretained(self).toOpaque())
        guard let tap,let source=CFMachPortCreateRunLoopSource(kCFAllocatorDefault,tap,0) else {
            self.tap=nil;errorKey="macOS klavye temizleme modunu başlatamadı.";return
        }
        self.source=source
        deadline=ProcessInfo.processInfo.systemUptime+60
        CFRunLoopAddSource(CFRunLoopGetMain(),source,.commonModes)
        CGEvent.tapEnable(tap:tap,enable:true)
        active=true;remaining=60
        timer=Timer(timeInterval:0.25,repeats:true) { [weak self] _ in
            guard let self else {return}
            let left=max(0,Int(ceil(self.deadline-ProcessInfo.processInfo.systemUptime)))
            if left == 0 || !CGEvent.tapIsEnabled(tap:tap) {self.stop()} else {self.remaining=left}
        }
        RunLoop.main.add(timer!,forMode:.common)
    }
    func stop() {
        deadline=0
        timer?.invalidate();timer=nil
        if let tap {CGEvent.tapEnable(tap:tap,enable:false)}
        if let source {CFRunLoopRemoveSource(CFRunLoopGetMain(),source,.commonModes)}
        if let tap {CFMachPortInvalidate(tap)}
        source=nil;tap=nil;active=false;remaining=0
    }
}

