import AppKit
@main struct KeyboardCleaningChecks {
    static func main() {
        for type in [CGEventType.keyDown,.keyUp,.flagsChanged] {
            precondition(KiyiKeyboardCleaningService.blocks(type,mediaKey:false,now:10,deadline:11))
            precondition(!KiyiKeyboardCleaningService.blocks(type,mediaKey:false,now:11,deadline:11))
            precondition(!KiyiKeyboardCleaningService.blocks(type,mediaKey:false,now:12,deadline:11))
        }
        for type in [CGEventType.leftMouseDown,.leftMouseUp,.mouseMoved,.scrollWheel,.rightMouseDown,.tapDisabledByTimeout,.tapDisabledByUserInput] {
            precondition(!KiyiKeyboardCleaningService.blocks(type,mediaKey:false,now:10,deadline:11))
        }
        let system=CGEventType(rawValue:14)!
        precondition(KiyiKeyboardCleaningService.blocks(system,mediaKey:true,now:10,deadline:11))
        precondition(!KiyiKeyboardCleaningService.blocks(system,mediaKey:false,now:10,deadline:11))
        print("PASS: cleaning blocks key down/up/modifiers/media, preserves mouse/scroll/system events, and fails open after deadline")
    }
}
