import AppKit
import SwiftUI
import Defaults
extension Defaults.Keys {static let kiyiLanguage=Key<String>("calendarFixtureLanguage",default:"tr")}
extension Color {static var effectiveAccent:Color {.teal}}
func KiyiL(_ key:String)->String {
    let app=ProcessInfo.processInfo.environment["KIYI_TEST_APP"]!
    let bundle=Bundle(path:app+"/Contents/Resources/"+Defaults[.kiyiLanguage]+".lproj")!
    return bundle.localizedString(forKey:key,value:key,table:nil)
}
@main struct CalendarLayoutChecks {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let output=URL(fileURLWithPath:CommandLine.arguments[1])
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let model=KiyiCalendarStore.layoutFixture()
        var count=0
        for language in ["tr","en","de"] {
            Defaults[.kiyiLanguage]=language
            for size in [CGSize(width:660,height:380),CGSize(width:840,height:480),CGSize(width:420,height:610)] {
                let window=NSWindow(contentRect:CGRect(origin:.zero,size:size),styleMask:[.titled],backing:.buffered,defer:false)
                let view=kiyiInstallLockContent(KiyiCalendarPanel(model:model).padding(16).background(.black).preferredColorScheme(.dark).environment(\.locale,Locale(identifier:language)),in:window)
                window.setContentSize(size);view.frame=CGRect(origin:.zero,size:size);window.makeKeyAndOrderFront(nil)
                RunLoop.main.run(until:Date().addingTimeInterval(0.35));view.layoutSubtreeIfNeeded()
                precondition(!view.hasAmbiguousLayout)
                precondition(abs(window.contentLayoutRect.height-size.height)<2 && abs(window.contentLayoutRect.width-size.width)<2)
                let bitmap=view.bitmapImageRepForCachingDisplay(in:view.bounds)!
                view.cacheDisplay(in:view.bounds,to:bitmap)
                try bitmap.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent("calendar-\(language)-\(Int(size.width)).png"))
                window.orderOut(nil);count+=1
            }
        }
        print("PASS: \(count) actual calendar SwiftUI layouts in three locales with long titles, writable/read-only sources and scrolling agenda; fixture never writes EventKit")
    }
}
