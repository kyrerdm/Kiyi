import AppKit
import AVFoundation
import SwiftUI
import Defaults

enum ContentType {case normal}
enum NotchState {case open,closed}
enum NotchViews {case home,shelf,calendar}
enum TestPeekType {case music}
struct TestPeek {var show=false;var type=TestPeekType.music}
enum TestHideOption:String,Defaults.Serializable {case never,always}
extension Defaults.Keys {
    static let hideNotchOption=Key<TestHideOption>("panelCheckHideMode",default:.never)
    static let hideTitleBar=Key<Bool>("panelCheckTitleBar",default:false)
    static let openShelfByDefault=Key<Bool>("panelCheckShelfDefault",default:false)
}
struct BoringAnimations {var animation:Animation? {nil}}
@MainActor final class BoringViewCoordinator:ObservableObject {
    static let shared=BoringViewCoordinator()
    @Published var currentView=NotchViews.home
    var sneakPeek=TestPeek()
    var openLastTabByDefault=false
    var helloAnimationRunning=false
    private var openPanels=Set<UUID>()
    var hasOpenPanels:Bool {!openPanels.isEmpty}
    func setPanelOpen(_ open:Bool,id:UUID) {if open {openPanels.insert(id)} else {openPanels.remove(id)}}
}
@MainActor final class FullscreenMediaDetector:ObservableObject {
    static let shared=FullscreenMediaDetector()
    @Published var fullscreenStatus:[String:Bool]=[:]
}
final class WebcamManager {
    static let shared=WebcamManager()
    var authorizationStatus=AVAuthorizationStatus.notDetermined
    var isSessionRunning=false
    var cameraAvailable=false
    func stopSession(){}
    func startSession(){}
    func checkAndRequestVideoAuthorization(){fatalError("Camera must not be requested in panel checks")}
}
final class MusicManager {static let shared=MusicManager();func forceUpdate(){}}
@MainActor final class SharingStateManager {static let shared=SharingStateManager();var preventNotchClose=false}
final class ShelfStateViewModel {static let shared=ShelfStateViewModel();var isEmpty=true}
extension NSScreen {static func screen(withUUID:String)->NSScreen? {nil}}
@MainActor func getClosedNotchSize(screenUUID:String?=nil)->CGSize {CGSize(width:200,height:32)}
@MainActor func getScreenFrame(_ id:String?)->CGRect? {CGRect(x:0,y:0,width:id=="small" ? 800 : 1440,height:id=="small" ? 600 : 900)}
@MainActor func kiyiOpenNotchSize(screenUUID:String?)->CGSize {
    KiyiPanelLayoutPolicy.openSize(base:CGSize(width:630,height:225),calendar:BoringViewCoordinator.shared.currentView == .calendar,screen:getScreenFrame(screenUUID)!.size)
}
@MainActor func kiyiHostWindowSize(screenUUID:String?)->CGSize {
    KiyiPanelLayoutPolicy.hostSize(base:CGSize(width:630,height:225),screen:getScreenFrame(screenUUID)!.size)
}
