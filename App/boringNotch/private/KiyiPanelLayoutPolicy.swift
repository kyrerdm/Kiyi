import Foundation

/// Keep the native host stable across tabs. Only the visible, hit-tested SwiftUI
/// island changes size; an inactive display never gets to reset navigation.
enum KiyiPanelLayoutPolicy {
    static func openSize(base:CGSize, calendar:Bool, screen:CGSize)->CGSize {
        let screenWidth=screen.width.isFinite ? max(320,screen.width) : 1280
        let screenHeight=screen.height.isFinite ? max(320,screen.height) : 800
        let width=base.width.isFinite ? base.width : 460
        let height=base.height.isFinite ? base.height : 190
        return CGSize(width:min(max(calendar ? 720 : 320,width),max(320,screenWidth-48)),
                      height:min(max(calendar ? 440 : 140,height),max(240,screenHeight-100)))
    }
    static func hostSize(base:CGSize,screen:CGSize)->CGSize {
        let normal=openSize(base:base,calendar:false,screen:screen)
        let calendar=openSize(base:base,calendar:true,screen:screen)
        return CGSize(width:max(680,normal.width,calendar.width),height:max(normal.height,calendar.height)+20)
    }
}
