//
//  BoringViewCoordinator.swift
//  boringNotch
//
//  Created by Alexander on 2024-11-20.
//

import AppKit
import Combine
import Defaults
import SwiftUI

enum SneakContentType {
    case brightness
    case volume
    case backlight
    case music
    case mic
    case battery
    case download
}

struct sneakPeek {
    var show: Bool = false
    var type: SneakContentType = .music
    var value: CGFloat = 0
    var icon: String = ""
}

struct SharedSneakPeek: Codable {
    var show: Bool
    var type: String
    var value: String
    var icon: String
}

enum BrowserType {
    case chromium
    case safari
}

struct ExpandedItem {
    var show: Bool = false
    var type: SneakContentType = .battery
    var value: CGFloat = 0
    var browser: BrowserType = .chromium
}

@MainActor
class BoringViewCoordinator: ObservableObject {
    static let shared = BoringViewCoordinator()

    private var presentation = KiyiPresentationPolicy(startedAt: ProcessInfo.processInfo.systemUptime)
    private var openPanels: Set<UUID> = []
    var hasOpenPanels: Bool { !openPanels.isEmpty }
    var isPresentationReady: Bool { ProcessInfo.processInfo.systemUptime >= presentation.readyAt }
    @Published private(set) var privacyPromptVisible = false

    func setPrivacyPromptVisible(_ visible: Bool) {
        guard privacyPromptVisible != visible else { return }
        privacyPromptVisible = visible
        if visible {
            clearTransientViews()
            presentation.clear()
        }
    }

    func setPanelOpen(_ open: Bool, id: UUID) {
        if open {
            let wasClosed = openPanels.isEmpty
            openPanels.insert(id)
            if wasClosed {
                clearTransientViews()
                presentation.clear()
            }
        } else {
            openPanels.remove(id)
        }
    }

    func beginTransient(_ kind: KiyiTransientKind, duration: TimeInterval) -> Bool {
        guard !privacyPromptVisible,
              presentation.request(kind, now: ProcessInfo.processInfo.systemUptime,
                                   duration: duration, panelOpen: !openPanels.isEmpty,
                                   showHUDInOpenPanel: Defaults[.showOpenNotchHUD]) else { return false }
        // Cross-source timers cannot leave a second surface behind.
        if kind != .airpods { AdaAirPods.shared.dismissConnection() }
        if sneakPeek.show, kind != sneakPeek.type.transientKind { sneakPeek.show = false }
        if expandingView.show { expandingView.show = false }
        return true
    }

    func finishTransient(_ kind: KiyiTransientKind) { presentation.finish(kind) }

    private func clearTransientViews() {
        if sneakPeek.show { sneakPeek.show = false }
        if expandingView.show { expandingView.show = false }
        AdaAirPods.shared.dismissConnection()
    }

    @Published var currentView: NotchViews = .home
    @Published var helloAnimationRunning: Bool = false
    private var sneakPeekDispatch: DispatchWorkItem?
    private var expandingViewDispatch: DispatchWorkItem?

    @AppStorage("firstLaunch") var firstLaunch: Bool = true
    @AppStorage("showWhatsNew") var showWhatsNew: Bool = true
    @AppStorage("musicLiveActivityEnabled") var musicLiveActivityEnabled: Bool = true
    @AppStorage("currentMicStatus") var currentMicStatus: Bool = true

    @AppStorage("alwaysShowTabs") var alwaysShowTabs: Bool = true {
        didSet {
            if !alwaysShowTabs {
                openLastTabByDefault = false
                if ShelfStateViewModel.shared.isEmpty || !Defaults[.openShelfByDefault] {
                    currentView = .home
                }
            }
        }
    }

    @AppStorage("openLastTabByDefault") var openLastTabByDefault: Bool = false {
        didSet {
            if openLastTabByDefault {
                alwaysShowTabs = true
            }
        }
    }
    
    @Default(.hudReplacement) var hudReplacement: Bool
    
    // Legacy storage for migration
    @AppStorage("preferred_screen_name") private var legacyPreferredScreenName: String?
    
    // New UUID-based storage
    @AppStorage("preferred_screen_uuid") var preferredScreenUUID: String? {
        didSet {
            if let uuid = preferredScreenUUID {
                selectedScreenUUID = uuid
            }
            NotificationCenter.default.post(name: Notification.Name.selectedScreenChanged, object: nil)
        }
    }

    @Published var selectedScreenUUID: String = NSScreen.main?.displayUUID ?? ""

    @Published var optionKeyPressed: Bool = true
    private var hudReplacementCancellable: AnyCancellable?

    private init() {
        // Perform migration from name-based to UUID-based storage
        if preferredScreenUUID == nil, let legacyName = legacyPreferredScreenName {
            // Try to find screen by name and migrate to UUID
            if let screen = NSScreen.screens.first(where: { $0.localizedName == legacyName }),
               let uuid = screen.displayUUID {
                preferredScreenUUID = uuid
                NSLog("✅ Migrated display preference from name '\(legacyName)' to UUID '\(uuid)'")
            } else {
                // Fallback to main screen if legacy screen not found
                preferredScreenUUID = NSScreen.main?.displayUUID
                NSLog("⚠️ Could not find display named '\(legacyName)', falling back to main screen")
            }
            // Clear legacy value after migration
            legacyPreferredScreenName = nil
        } else if preferredScreenUUID == nil {
            // No legacy value, use main screen
            preferredScreenUUID = NSScreen.main?.displayUUID
        }
        
        selectedScreenUUID = preferredScreenUUID ?? NSScreen.main?.displayUUID ?? ""
        hudReplacementCancellable = Defaults.publisher(.hudReplacement)
            .receive(on: DispatchQueue.main)
            .sink { change in
                if change.newValue {
                    MediaKeyInterceptor.shared.start()
                } else {
                    MediaKeyInterceptor.shared.stop()
                }
            }

        helloAnimationRunning = firstLaunch
    }
    
    @objc func sneakPeekEvent(_ notification: Notification) {
        let decoder = JSONDecoder()
        if let decodedData = try? decoder.decode(
            SharedSneakPeek.self, from: notification.userInfo?.first?.value as! Data)
        {
            let contentType =
                decodedData.type == "brightness"
                ? SneakContentType.brightness
                : decodedData.type == "volume"
                    ? SneakContentType.volume
                    : decodedData.type == "backlight"
                        ? SneakContentType.backlight
                        : decodedData.type == "mic"
                            ? SneakContentType.mic : SneakContentType.brightness

            let formatter = NumberFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.numberStyle = .decimal
            let value = CGFloat((formatter.number(from: decodedData.value) ?? 0.0).floatValue)
            let icon = decodedData.icon

            print("Decoded: \(decodedData), Parsed value: \(value)")

            toggleSneakPeek(status: decodedData.show, type: contentType, value: value, icon: icon)

        } else {
            print("Failed to decode JSON data")
        }
    }

    func toggleSneakPeek(
        status: Bool, type: SneakContentType, duration: TimeInterval = 1.5, value: CGFloat = 0,
        icon: String = ""
    ) {
        guard type == .music || Defaults[.hudReplacement] else { return }
        guard status else {
            if sneakPeek.show, sneakPeek.type == type { hideSneakPeek() }
            return
        }
        guard beginTransient(type.transientKind, duration: duration) else { return }
        self.sneakPeekDuration = duration
        self.sneakPeek = .init(show: true, type: type, value: value, icon: icon)

        if type == .mic {
            currentMicStatus = value == 1
        }
    }

    private var sneakPeekDuration: TimeInterval = 1.5
    private var sneakPeekTask: Task<Void, Never>?

    private func hideSneakPeek() {
        finishTransient(sneakPeek.type.transientKind)
        sneakPeek.show = false
    }

    private func scheduleSneakPeekHide(after duration: TimeInterval) {
        sneakPeekTask?.cancel()

        sneakPeekTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(duration)) } catch { return }
            guard !Task.isCancelled else { return }
            self?.hideSneakPeek()
        }
    }

    @Published var sneakPeek: sneakPeek = .init() {
        didSet {
            if sneakPeek.show {
                scheduleSneakPeekHide(after: sneakPeekDuration)
            } else {
                sneakPeekTask?.cancel()
            }
        }
    }

    func toggleExpandingView(
        status: Bool,
        type: SneakContentType,
        value: CGFloat = 0,
        browser: BrowserType = .chromium
    ) {
        let kind: KiyiTransientKind = type == .music ? .music : .battery
        if status && type == .battery && !Defaults[.showPowerStatusNotifications] { return }
        if status { guard beginTransient(kind, duration: type == .download ? 2 : 3) else { return } }
        else { finishTransient(kind) }
        withAnimation(.smooth) {
            self.expandingView = .init(show: status, type: type, value: value, browser: browser)
        }
    }

    private var expandingViewTask: Task<Void, Never>?

    @Published var expandingView: ExpandedItem = .init() {
        didSet {
            if expandingView.show {
                expandingViewTask?.cancel()
                let duration: TimeInterval = (expandingView.type == .download ? 2 : 3)
                let currentType = expandingView.type
                expandingViewTask = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(duration))
                    guard let self = self, !Task.isCancelled else { return }
                    self.toggleExpandingView(status: false, type: currentType)
                }
            } else {
                expandingViewTask?.cancel()
            }
        }
    }
    
    func showEmpty() {
        currentView = .home
    }
}

private extension SneakContentType {
    var transientKind: KiyiTransientKind { self == .music ? .music : .hud }
}
