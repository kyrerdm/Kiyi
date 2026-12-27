import AppKit
import SwiftUI

@main struct PanelNavigationChecks {
    @MainActor static func main() {
        _ = NSApplication.shared
        let coordinator=BoringViewCoordinator.shared
        let primary=BoringViewModel(screenUUID:"large")
        let inactive=BoringViewModel(screenUUID:"small")
        primary.open()
        let stableSize=primary.hostingSize
        let panel=KiyiFullscreenPanel(contentRect:CGRect(x:-10000,y:-10000,width:stableSize.width,height:stableSize.height),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isReleasedWhenClosed=false
        let host=kiyiInstallLockContent(Rectangle().frame(width:primary.notchSize.width,height:primary.notchSize.height).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top),in:panel)
        panel.orderFrontRegardless()
        let stableFrame=panel.frame
        for _ in 0..<30 {
            for tab in [NotchViews.shelf,.calendar,.home] {
                coordinator.currentView=tab
                primary.refreshLayout()
                inactive.refreshLayout()
                // This call exercised the old adjustWindowPosition path. It
                // must be idempotent, not navigate the active display home.
                inactive.close()
                precondition(coordinator.currentView==tab,"An inactive display reset the selected tab")
                precondition(primary.notchState == .open && inactive.notchState == .closed)
                precondition(primary.hostingSize==stableSize)
                let contentSize=primary.notchSize
                host.rootView=Rectangle().frame(width:contentSize.width,height:contentSize.height).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
                host.layoutSubtreeIfNeeded()
                precondition(panel.frame==stableFrame,"Tab content resized/moved the native panel")
                precondition(contentSize.width<=primary.hostingSize.width && contentSize.height<primary.hostingSize.height)
            }
        }
        let secondary=BoringViewModel(screenUUID:"small")
        secondary.open();coordinator.currentView = .calendar
        primary.close()
        precondition(coordinator.currentView == .calendar && coordinator.hasOpenPanels,"Closing one display reset another open panel")
        secondary.close()
        precondition(coordinator.currentView == .home && !coordinator.hasOpenPanels)
        primary.open();SharingStateManager.shared.preventNotchClose=true;primary.close()
        precondition(primary.notchState == .open,"Sharing interaction unexpectedly closed the island")
        SharingStateManager.shared.preventNotchClose=false;primary.close()
        let narrow=KiyiPanelLayoutPolicy.openSize(base:CGSize(width:630,height:225),calendar:true,screen:CGSize(width:600,height:500))
        precondition(narrow.width<=552 && narrow.height<=400)
        let safe=KiyiPanelLayoutPolicy.hostSize(base:CGSize(width:Double.nan,height:Double.infinity),screen:CGSize(width:1440,height:900))
        precondition(safe.width.isFinite && safe.height.isFinite)
        panel.close()
        print("PASS: 90 actual view-model tab switches with an inactive second display, stable native NSPanel bounds, multiple open displays, normal close, sharing guard and screen limits")
    }
}
