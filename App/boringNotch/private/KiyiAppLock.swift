import AppKit
import Combine
import Foundation
import LocalAuthentication

struct KiyiProtectedApp: Codable, Equatable, Identifiable {
    let id: String
    let name: String

    private static let excluded: Set<String> = [
        "local.kayra.adanotch", "com.apple.finder", "com.apple.dock", "com.apple.loginwindow",
        "com.apple.systempreferences", "com.apple.SecurityAgent", "com.apple.ActivityMonitor",
        "com.apple.WindowManager", "com.apple.notificationcenterui", "com.apple.controlcenter"
    ]

    static func supports(_ id: String) -> Bool {
        !id.isEmpty && id != Bundle.main.bundleIdentifier && !excluded.contains(id)
            && !id.hasPrefix("local.kayra.adanotch.")
    }

    init?(url: URL) {
        guard url.pathExtension.lowercased() == "app", let bundle = Bundle(url: url),
              let id = bundle.bundleIdentifier, Self.supports(id),
              bundle.object(forInfoDictionaryKey: "CFBundlePackageType") as? String == "APPL",
              bundle.object(forInfoDictionaryKey: "LSUIElement") as? Bool != true,
              bundle.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool != true else { return nil }
        self.id = id
        name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? url.deletingPathExtension().lastPathComponent
    }
}

struct KiyiAppLockConfiguration: Codable, Equatable {
    var apps: [KiyiProtectedApp] = []
    var enabled = false
    var hasPassword = false
    var relockOnSwitch = true
}

@MainActor
final class KiyiAppLock: ObservableObject {
    static let shared = KiyiAppLock()

    enum Action {
        case unlock(KiyiAppLockProcess)
        case disable
        case select([KiyiProtectedApp])
        case changeRelock(Bool)
    }

    struct Request: Identifiable {
        let id = UUID()
        let action: Action
        let title: String
        let detail: String
        let icon: NSImage?
    }

    @Published private(set) var configuration: KiyiAppLockConfiguration
    @Published private(set) var request: Request?
    @Published private(set) var busy = false
    @Published private(set) var isConcealing = false
    @Published private(set) var error: String?
    @Published private(set) var secondsUntilRetry = 0
    @Published private(set) var passwordError: String?
    @Published private(set) var savingPassword = false
    @Published private(set) var privacyIssue: String?

    private let defaults: UserDefaults
    private let storageKey = "kiyiAppPrivacyConfiguration"
    private let credentials: KiyiAppLockCredentials
    private let window = KiyiAppLockWindow()
    private var session = KiyiAppLockSession()
    private var observers = Set<AnyCancellable>()
    private var retryTicker: Task<Void, Never>?
    private var concealment: Task<Void, Never>?
    private var concealmentID: UUID?
    private var verificationID: UUID?
    private var presentationGraceUntil: TimeInterval = 0
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    private var sleeping = false
    private var screenLocked = false
    private var listening = false

    var active: Bool { configuration.enabled && configuration.hasPassword && !configuration.apps.isEmpty }

    init(defaults: UserDefaults = .standard, credentials: KiyiAppLockCredentials = .init()) {
        self.defaults = defaults
        self.credentials = credentials
        var saved = defaults.data(forKey: storageKey)
            .flatMap { try? JSONDecoder().decode(KiyiAppLockConfiguration.self, from: $0) } ?? .init()
        saved.apps = saved.apps.filter { KiyiProtectedApp.supports($0.id) }
        configuration = saved
    }

    func start(screenLocked: Bool) {
        guard !listening else { return }
        listening = true
        self.screenLocked = screenLocked
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didUnhideApplicationNotification, NSWorkspace.didHideApplicationNotification,
                     NSWorkspace.didTerminateApplicationNotification] {
            workspace.publisher(for: name).receive(on: DispatchQueue.main)
                .sink { [weak self] in self?.workspaceChanged($0) }.store(in: &observers)
        }
        workspace.publisher(for: NSWorkspace.willSleepNotification).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.sleeping = true; self?.lockAll() }.store(in: &observers)
        workspace.publisher(for: NSWorkspace.didWakeNotification).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.sleeping = false; self?.reconcile() }.store(in: &observers)
        workspace.publisher(for: NSWorkspace.activeSpaceDidChangeNotification).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reconcile() }.store(in: &observers)
        reconcile()
    }

    func setScreenLocked(_ locked: Bool) {
        screenLocked = locked
        if locked { lockAll() } else { reconcile() }
    }

    func cancel() {
        request = nil
        error = nil
        verificationID = nil
        retryTicker?.cancel()
        stopConcealment()
        window.dismiss()
    }

    func lockAll() {
        session.revokeAll()
        cancel()
        if active { hideLockedApps() }
    }

    func setEnabled(_ value: Bool) {
        if value {
            guard configuration.hasPassword, !configuration.apps.isEmpty else { return }
            save { $0.enabled = true }
            reconcile()
        } else if active {
            present(.disable, title: "Korumayı kapat", detail: "Bu değişikliği onaylamak için Kıyı parolanı gir.")
        }
    }

    func updateSelection(_ apps: [KiyiProtectedApp]) {
        var seen = Set<String>()
        let valid = apps.filter { KiyiProtectedApp.supports($0.id) && seen.insert($0.id).inserted }
        guard valid != configuration.apps else { return }
        if active {
            present(.select(valid), title: "Kilit listesini değiştir", detail: "Bu değişikliği onaylamak için Kıyı parolanı gir.")
        } else { applySelection(valid) }
    }

    func changeRelock(_ enabled: Bool) {
        guard configuration.relockOnSwitch != enabled else { return }
        if active {
            present(.changeRelock(enabled), title: "Kilit davranışını değiştir", detail: "Bu değişikliği onaylamak için Kıyı parolanı gir.")
        } else { save { $0.relockOnSwitch = enabled } }
    }

    func submit(_ password: String, for requestID: UUID) {
        guard let pending = request, pending.id == requestID, !busy, !savingPassword, !isConcealing,
              session.retryAt <= now, !password.isEmpty, password.utf8.count <= 256 else { return }
        busy = true
        verificationID = requestID
        Task { @MainActor in
            defer { busy = false }
            do {
                let verified = try await credentials.verify(password)
                guard verificationID == requestID, request?.id == requestID,
                      !screenLocked, !sleeping else { return }
                if verified {
                    session.recordSuccess()
                    complete(pending.action)
                } else {
                    session.recordFailure(at: now)
                    error = "Kıyı parolası yanlış."
                    updateRetryCountdown()
                }
            } catch {
                guard verificationID == requestID else { return }
                self.error = "Kıyı parolası Anahtar Zinciri’nden okunamadı."
            }
        }
    }

    /// When recovering, macOS owns the system authentication dialog and its credentials.
    func savePassword(_ password: String, confirmation: String, current: String, recovering: Bool) async -> Bool {
        guard !savingPassword, !busy else { return false }
        passwordError = nil
        guard KiyiAppLockPasswordRecord.accepts(password) else {
            passwordError = "En az 8 karakterlik bir Kıyı parolası seç."
            return false
        }
        guard password == confirmation else {
            passwordError = "Yeni parolalar eşleşmiyor."
            return false
        }
        guard recovering || !configuration.hasPassword || session.retryAt <= now else {
            passwordError = "Başka bir deneme yapmadan önce bekle."
            return false
        }
        savingPassword = true
        defer { savingPassword = false }
        do {
            if recovering {
                let context = LAContext()
                guard try await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                       localizedReason: KiyiL("Kıyı uygulama kilidi parolasını yenile")) else { return false }
            } else if configuration.hasPassword {
                guard try await credentials.verify(current) else {
                    session.recordFailure(at: now)
                    updateRetryCountdown()
                    passwordError = "Kıyı parolası yanlış."
                    return false
                }
            }
            guard !screenLocked, !sleeping else { return false }
            try await credentials.save(password, replacingExisting: recovering || configuration.hasPassword)
            session.recordSuccess()
            save { $0.hasPassword = true }
            lockAll()
            return true
        } catch {
            passwordError = recovering ? "Parola yenilenemedi." : "Parola kaydedilemedi. Anahtar Zinciri erişimini kontrol et."
            return false
        }
    }

    private func workspaceChanged(_ notification: Notification) {
        guard active, let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        let process = identity(of: app)
        switch notification.name {
        case NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didHideApplicationNotification:
            if let process { session.revoke(process) }
            if notification.name == NSWorkspace.didTerminateApplicationNotification,
               case .unlock(let requested) = request?.action, requested == process { cancel() }
        case NSWorkspace.didActivateApplicationNotification:
            let foreground = NSWorkspace.shared.frontmostApplication
            guard foreground?.processIdentifier == app.processIdentifier else { return }
            if app.processIdentifier == ProcessInfo.processInfo.processIdentifier, request != nil { return }
            if configuration.relockOnSwitch {
                let previous = session.granted.filter { $0 != process }
                for old in previous {
                    session.revoke(old)
                    if let previousApp = running(old) { hide(previousApp) }
                }
            }
            if let process, isLocked(process) { intercept(app, process: process) }
            else if request != nil, now >= presentationGraceUntil, !busy, !savingPassword { cancel() }
        default:
            guard let process, isLocked(process) else { return }
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == process.pid {
                intercept(app, process: process)
            } else { hide(app) }
        }
    }

    private func reconcile() {
        guard active else { return }
        let app = NSWorkspace.shared.frontmostApplication
        if let app, let process = identity(of: app), isLocked(process) {
            intercept(app, process: process)
        }
        hideLockedApps(excluding: app?.processIdentifier)
    }

    private func identity(of app: NSRunningApplication) -> KiyiAppLockProcess? {
        guard let id = app.bundleIdentifier, KiyiProtectedApp.supports(id) else { return nil }
        return .init(bundleID: id, pid: app.processIdentifier, launchedAt: app.launchDate)
    }

    private func running(_ process: KiyiAppLockProcess) -> NSRunningApplication? {
        guard let app = NSRunningApplication(processIdentifier: process.pid),
              !app.isTerminated, identity(of: app) == process else { return nil }
        return app
    }

    private func isLocked(_ process: KiyiAppLockProcess) -> Bool {
        active && configuration.apps.contains { $0.id == process.bundleID } && !session.granted.contains(process)
    }

    private func hideLockedApps(excluding pid: pid_t? = nil) {
        for app in NSWorkspace.shared.runningApplications where app.processIdentifier != pid && app.activationPolicy == .regular {
            if let process = identity(of: app), isLocked(process) { hide(app) }
        }
    }

    private func hide(_ app: NSRunningApplication) {
        if !app.isHidden { _ = app.hide() }
    }

    private func intercept(_ app: NSRunningApplication, process: KiyiAppLockProcess) {
        guard app.activationPolicy == .regular else { return }
        guard !screenLocked, !sleeping else { hide(app); return }
        if case .unlock(let previous) = request?.action, previous == process {
            hide(app)
            if !isConcealing { window.refocus() }
            return
        }
        stopConcealment()
        window.coverDisplays()
        isConcealing = true
        hide(app)
        let name = app.localizedName ?? configuration.apps.first { $0.id == process.bundleID }?.name ?? process.bundleID
        present(.unlock(process), title: name, detail: "Bu uygulamayı açmak için Kıyı parolanı gir.", icon: app.icon, appTitle: true)
        let token = request?.id
        concealmentID = token
        concealment = Task { @MainActor in
            for _ in 0..<8 {
                do { try await Task.sleep(for: .milliseconds(32)) } catch { return }
                guard concealmentID == token, request?.id == token, let target = running(process) else { break }
                if target.isHidden { break }
                hide(target)
            }
            guard concealmentID == token else { return }
            window.uncoverDisplays()
            concealmentID = nil
            isConcealing = false
            if let target = running(process), !target.isHidden, request?.id == token {
                privacyIssue = "macOS bu uygulamanın penceresini gizleyemedi."
                error = privacyIssue
            } else { privacyIssue = nil }
            if request?.id == token { window.refocus() }
        }
    }

    private func present(_ action: Action, title: String, detail: String, icon: NSImage? = nil, appTitle: Bool = false) {
        guard !screenLocked, !sleeping else { return }
        switch action {
        case .unlock: break
        default: stopConcealment()
        }
        error = nil
        verificationID = nil
        presentationGraceUntil = now + 0.35
        request = .init(action: action, title: appTitle ? title : KiyiL(title), detail: detail, icon: icon)
        updateRetryCountdown()
        window.present(model: self, takeFocus: !isConcealing)
    }

    private func complete(_ action: Action) {
        cancel()
        switch action {
        case .unlock(let process):
            guard isLocked(process), let app = running(process) else { return }
            session.grant(process)
            privacyIssue = nil
            NSApp.yieldActivation(to: app)
            _ = app.unhide()
            _ = app.activate()
        case .disable:
            session.revokeAll()
            save { $0.enabled = false }
            privacyIssue = nil
        case .select(let apps): applySelection(apps)
        case .changeRelock(let enabled): save { $0.relockOnSwitch = enabled }
        }
    }

    private func applySelection(_ apps: [KiyiProtectedApp]) {
        session.revokeAll()
        save {
            $0.apps = apps
            if apps.isEmpty { $0.enabled = false }
        }
        reconcile()
    }

    private func save(_ update: (inout KiyiAppLockConfiguration) -> Void) {
        var next = configuration
        update(&next)
        guard let data = try? JSONEncoder().encode(next) else { return }
        defaults.set(data, forKey: storageKey)
        configuration = next
    }

    private func stopConcealment() {
        concealmentID = nil
        concealment?.cancel()
        concealment = nil
        isConcealing = false
        window.uncoverDisplays()
    }

    private func updateRetryCountdown() {
        secondsUntilRetry = max(0, Int(ceil(session.retryAt - now)))
        retryTicker?.cancel()
        guard secondsUntilRetry > 0 else { return }
        retryTicker = Task { @MainActor in
            while secondsUntilRetry > 0 {
                do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                secondsUntilRetry = max(0, Int(ceil(session.retryAt - now)))
            }
        }
    }
}
