import AppKit
import SwiftUI

/// NSPanel normally already has a plain contentView. A nil check alone silently
/// leaves that empty view on screen instead of installing the custom clock.
@MainActor @discardableResult
func kiyiInstallLockContent<Content: View>(_ content: Content, in window: NSWindow) -> NSHostingView<Content> {
    if let host = window.contentView as? NSHostingView<Content> {
        host.rootView = content
        return host
    }
    let host = NSHostingView(rootView: content)
    host.sizingOptions = []
    window.contentView = host
    return host
}
