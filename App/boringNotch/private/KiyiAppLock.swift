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

enum KiyiAppRelockMode: String, Codable, CaseIterable, Identifiable {
    case immediately, twoMinutes, threeMinutes, whenClosed
    var id: Self { self }
    var delay: Duration? {
        switch self {
        case .immediately: .zero
        case .twoMinutes: .seconds(120)
        case .threeMinutes: .seconds(180)
        case .whenClosed: nil
        }
    }
    var title: String {
        switch self {
        case .immediately: "Hemen"
        case .twoMinutes: "2 dakika sonra"
        case .threeMinutes: "3 dakika sonra"
        case .whenClosed: "Uygulamadan çıkınca"
        }
    }
}

struct KiyiAppLockConfiguration: Codable, Equatable {
    var apps: [KiyiProtectedApp] = []
    var enabled = false
    var hasPassword = false
    var relockOnSwitch = true
    var relockMode: KiyiAppRelockMode?
    var pinLength: KiyiAppLockPINLength?
    var effectiveRelock: KiyiAppRelockMode { relockMode ?? (relockOnSwitch ? .immediately : .whenClosed) }
}

@MainActor
final class KiyiAppLock: ObservableObject {
    static let shared = KiyiAppLock()

    enum Action {
        case unlock(KiyiAppLockProcess)
        case disable
        case select([KiyiProtectedApp])
        case changeRelock(KiyiAppRelockMode)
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
    @Published private(set) var recoveryRequired = false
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
    private var pendingRelocks: [KiyiAppLockProcess: Task<Void, Never>] = [:]
    private var concealment: Task<Void, Never>?
    private var concealmentID: UUID?
    private var verificationID: UUID?
    private var presentationGraceUntil: TimeInterval = 0
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    private var sleeping = false
    private var screenLocked = false
    private var listening = false

    var active: Bool { configuration.enabled && configuration.hasPassword && !configuration.apps.isEmpty }

    func setIslandProvider(_ provider: @escaping () -> KiyiFullscreenPanel?) {
        window.islandProvider = provider
    }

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
        clearRequest()
        window.removeMasks()
        window.dismiss()
    }

    private func clearRequest() {
        request = nil
        error = nil
        recoveryRequired = false
        verificationID = nil
        retryTicker?.cancel()
        stopConcealment()
    }

    func lockAll() {
        session.revokeAll()
        cancelRelocks()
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

    func changeRelock(_ mode: KiyiAppRelockMode) {
        guard configuration.effectiveRelock != mode else { return }
        if active {
            present(.changeRelock(mode), title: "Kilit davranışını değiştir", detail: "Bu değişikliği onaylamak için Kıyı parolanı gir.")
        } else { save { $0.relockMode = mode } }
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
            } catch KiyiAppLockCredentialError.legacyAuthorizationRequired {
                guard verificationID == requestID else { return }
                recoveryRequired = true
                error = "Eski Kıyı parolasını ayarlardan bir kez yenile."
            } catch {
                guard verificationID == requestID else { return }
                self.error = "Kıyı parolası doğrulanamadı."
            }
        }
    }

    /// When recovering, macOS owns the system authentication dialog and its credentials.
    func savePassword(_ password: String, confirmation: String, current: String, recovering: Bool,
                      pinLength: KiyiAppLockPINLength? = nil) async -> Bool {
        guard !savingPassword, !busy else { return false }
        passwordError = nil
        guard pinLength?.accepts(password) ?? KiyiAppLockPasswordRecord.accepts(password) else {
            passwordError = pinLength == nil ? "En az 8 karakterlik bir Kıyı parolası seç." : "Seçtiğin uzunlukta rakamlardan oluşan bir PIN gir."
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
            try await credentials.save(password, replacingExisting: recovering || configuration.hasPassword, pinLength: pinLength)
            session.recordSuccess()
            save {
                $0.hasPassword = true
                $0.pinLength = pinLength
            }
            lockAll()
            return true
        } catch KiyiAppLockCredentialError.legacyAuthorizationRequired {
            passwordError = "Eski Kıyı parolasını ayarlardan bir kez yenile."
            return false
        } catch {
            passwordError = recovering ? "Parola yenilenemedi." : "Kıyı parolası kaydedilemedi."
            return false
        }
    }

    private func workspaceChanged(_ notification: Notification) {
        guard active, let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        let process = identity(of: app)
        switch notification.name {
        case NSWorkspace.didTerminateApplicationNotification:
            if let process {
                pendingRelocks.removeValue(forKey: process)?.cancel()
                session.revoke(process)
            }
            if case .unlock(let requested) = request?.action, requested == process { cancel() }
        case NSWorkspace.didHideApplicationNotification:
            if let process, app.isHidden { scheduleRelock(process) }
        case NSWorkspace.didActivateApplicationNotification:
            let foreground = NSWorkspace.shared.frontmostApplication
            guard foreground?.processIdentifier == app.processIdentifier else { return }
            if let process { pendingRelocks.removeValue(forKey: process)?.cancel() }
            for old in session.granted.filter({ $0 != process }) { scheduleRelock(old) }
            if app.processIdentifier == ProcessInfo.processInfo.processIdentifier { return }
            if let process, isLocked(process) { intercept(app, process: process) }
            else if request != nil, now >= presentationGraceUntil, !busy, !savingPassword { cancel() }
        default:
            guard let process, isLocked(process) else { return }
            if app.isActive || NSWorkspace.shared.frontmostApplication?.processIdentifier == process.pid {
                intercept(app, process: process)
            } else if notification.name == NSWorkspace.didLaunchApplicationNotification {
                // Launch Services can deliver launch before completing foreground activation.
                Task { @MainActor [weak self] in
                    do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
                    guard let self, self.isLocked(process), let target = self.running(process) else { return }
                    if target.isActive || NSWorkspace.shared.frontmostApplication?.processIdentifier == process.pid {
                        self.intercept(target, process: process)
                    } else { self.hide(target) }
                }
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
            if !isConcealing && !app.isHidden {
                window.coverWindows(of: process.pid)
                isConcealing = true
                hide(app)
                waitForConcealment(of: process)
                return
            }
            hide(app)
            if !isConcealing { window.refocus() }
            return
        }
        stopConcealment()
        window.coverWindows(of: process.pid)
        isConcealing = true
        hide(app)
        let name = app.localizedName ?? configuration.apps.first { $0.id == process.bundleID }?.name ?? process.bundleID
        present(.unlock(process), title: name, detail: "Bu uygulamayı açmak için Kıyı parolanı gir.", icon: app.icon, appTitle: true)
        waitForConcealment(of: process)
    }

    private func waitForConcealment(of process: KiyiAppLockProcess) {
        guard let token = request?.id else { cancel(); return }
        concealmentID = token
        concealment = Task { @MainActor in
            for _ in 0..<8 {
                do { try await Task.sleep(for: .milliseconds(32)) } catch { return }
                guard concealmentID == token, request?.id == token, let target = running(process) else { break }
                if target.isHidden {
                    // A cold launch can register its first window after the activation event.
                    if window.hasMasks || window.coverWindows(of: process.pid, includingHidden: true) { break }
                } else { hide(target) }
            }
            guard concealmentID == token else { return }
            concealmentID = nil
            concealment = nil
            isConcealing = false
            if let target = running(process), !target.isHidden, request?.id == token {
                privacyIssue = "macOS bu uygulamanın penceresini gizleyemedi."
                error = privacyIssue
            } else {
                privacyIssue = nil
                window.showBlur()
            }
            if request?.id == token { window.refocus() }
        }
    }

    private func present(_ action: Action, title: String, detail: String, icon: NSImage? = nil, appTitle: Bool = false) {
        guard !screenLocked, !sleeping else { return }
        switch action {
        case .unlock: break
        default:
            stopConcealment()
            window.removeMasks()
        }
        error = nil
        recoveryRequired = false
        verificationID = nil
        presentationGraceUntil = now + 0.35
        request = .init(action: action, title: appTitle ? title : KiyiL(title), detail: detail, icon: icon)
        updateRetryCountdown()
        if !window.present(model: self, takeFocus: !isConcealing) { cancel() }
    }

    private func complete(_ action: Action) {
        switch action {
        case .unlock(let process):
            guard isLocked(process), let app = running(process) else { cancel(); return }
            clearRequest()
            session.grant(process)
            privacyIssue = nil
            window.dismiss(restoreFocus: false)
            NSApp.yieldActivation(to: app)
            _ = app.unhide()
            _ = app.activate()
            window.reveal(app)
        case .disable:
            cancel()
            session.revokeAll()
            cancelRelocks()
            save { $0.enabled = false }
            privacyIssue = nil
        case .select(let apps):
            cancel()
            applySelection(apps)
        case .changeRelock(let mode):
            cancel()
            save { $0.relockMode = mode }
            cancelRelocks()
            let foreground = NSWorkspace.shared.frontmostApplication?.processIdentifier
            for process in session.granted where process.pid != foreground { scheduleRelock(process) }
        }
    }

    private func applySelection(_ apps: [KiyiProtectedApp]) {
        session.revokeAll()
        cancelRelocks()
        save {
            $0.apps = apps
            if apps.isEmpty { $0.enabled = false }
        }
        reconcile()
    }

    private func scheduleRelock(_ process: KiyiAppLockProcess) {
        guard session.granted.contains(process), pendingRelocks[process] == nil,
              let delay = configuration.effectiveRelock.delay else { return }
        if delay == .zero { relock(process); return }
        pendingRelocks[process] = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            guard let self, !Task.isCancelled else { return }
            self.pendingRelocks.removeValue(forKey: process)
            self.relock(process)
        }
    }

    private func relock(_ process: KiyiAppLockProcess) {
        let app = running(process)
        // Workspace can report the return just after the timer fires.
        if app?.isHidden == false, NSWorkspace.shared.frontmostApplication?.processIdentifier == process.pid { return }
        session.revoke(process)
        if let app { hide(app) }
    }

    private func cancelRelocks() {
        for task in pendingRelocks.values { task.cancel() }
        pendingRelocks.removeAll()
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
