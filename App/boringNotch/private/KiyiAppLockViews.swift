import AppKit
import Defaults
import SwiftUI
import UniformTypeIdentifiers

private final class KiyiPrivacyBackdrop: NSVisualEffectView {
    private let veil = NSView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        material = .hudWindow
        blendingMode = .behindWindow
        state = .active
        appearance = NSAppearance(named: .darkAqua)
        veil.frame = bounds
        veil.autoresizingMask = [.width, .height]
        veil.wantsLayer = true
        addSubview(veil)
        conceal()
    }

    required init?(coder: NSCoder) { nil }

    func conceal() { veil.layer?.backgroundColor = NSColor.black.cgColor }

    func showBlur() {
        let opaque = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        veil.layer?.backgroundColor = NSColor.black.withAlphaComponent(opaque ? 1 : 0.46).cgColor
    }
}

@MainActor
final class KiyiAppLockWindow {
    var islandProvider: (() -> KiyiFullscreenPanel?)?
    private weak var island: KiyiFullscreenPanel?
    private var previousContent: NSView?
    private weak var previousKeyWindow: NSWindow?
    private var originalSharing: NSWindow.SharingType = .readOnly
    private var originalAlpha: CGFloat = 1
    private var islandCloseObserver: Any?
    private var masks: [NSPanel] = []
    private var fadeTask: Task<Void, Never>?

    var hasMasks: Bool { !masks.isEmpty }

    @discardableResult
    func coverWindows(of pid: pid_t, includingHidden: Bool = false) -> Bool {
        removeMasks()
        let options: CGWindowListOption = includingHidden ? [.excludeDesktopElements] : [.optionOnScreenOnly, .excludeDesktopElements]
        guard let mainTop = NSScreen.screens.first?.frame.maxY,
              let entries = CGWindowListCopyWindowInfo(options, kCGNullWindowID)
                as? [[String: Any]] else { return false }

        // Window metadata gives geometry without reading the app's contents.
        let displayFrames = NSScreen.screens.map(\.frame)
        let frames = entries.flatMap { entry -> [CGRect] in
            guard (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                  (entry[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds), rect.width >= 30, rect.height >= 30 else { return [] }
            let frame = CGRect(x: rect.minX, y: mainTop - rect.maxY, width: rect.width, height: rect.height)
            return displayFrames.map { $0.intersection(frame) }.filter { !$0.isNull && !$0.isEmpty }
        }

        for frame in frames where !masks.contains(where: { $0.frame == frame }) {
            let mask = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
            mask.backgroundColor = .clear
            mask.isOpaque = false
            mask.hasShadow = false
            mask.hidesOnDeactivate = false
            mask.isReleasedWhenClosed = false
            mask.isExcludedFromWindowsMenu = true
            mask.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            mask.level = .mainMenu + 2
            mask.identifier = NSUserInterfaceItemIdentifier("KiyiPrivacyBackdrop")
            mask.contentView = KiyiPrivacyBackdrop(frame: CGRect(origin: .zero, size: frame.size))
            masks.append(mask)
            mask.orderFrontRegardless()
        }
        return hasMasks
    }

    func showBlur() {
        for mask in masks { (mask.contentView as? KiyiPrivacyBackdrop)?.showBlur() }
    }

    func removeMasks() {
        fadeTask?.cancel()
        fadeTask = nil
        for mask in masks { mask.orderOut(nil) }
        masks.removeAll()
    }

    func reveal(_ app: NSRunningApplication) {
        guard !masks.isEmpty else { return }
        fadeTask?.cancel()
        for mask in masks { mask.ignoresMouseEvents = true }
        fadeTask = Task { @MainActor [weak self] in
            for _ in 0..<5 {
                if !app.isHidden || app.isTerminated { break }
                do { try await Task.sleep(for: .milliseconds(24)) } catch { return }
            }
            guard let self, !Task.isCancelled else { return }
            self.showBlur()
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let clock = ContinuousClock()
                let start = clock.now
                while !Task.isCancelled {
                    let elapsed = start.duration(to: clock.now).components
                    let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
                    let progress = min(1, seconds / 0.25)
                    let opacity = 1 - progress * progress * (3 - 2 * progress)
                    for mask in self.masks { mask.alphaValue = opacity }
                    if progress >= 1 { break }
                    do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
                }
            }
            guard !Task.isCancelled else { return }
            self.removeMasks()
        }
    }

    func present(model: KiyiAppLock, takeFocus: Bool) -> Bool {
        guard let window = island ?? islandProvider?() else { return false }
        if island == nil {
            previousContent = window.contentView
            previousKeyWindow = NSApp.keyWindow
            originalSharing = window.sharingType
            originalAlpha = window.alphaValue
            island = window
            islandCloseObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main
            ) { [weak self, weak window, weak model] _ in
                Task { @MainActor in
                    guard let window, self?.island === window else { return }
                    model?.cancel()
                }
            }
        }

        window.privacyPromptMode = true
        window.alphaValue = 1
        window.sharingType = .none
        BoringViewCoordinator.shared.setPrivacyPromptVisible(true)
        kiyiInstallLockContent(KiyiAppLockPrompt(model: model), in: window)
        if takeFocus { refocus() } else { window.orderFrontRegardless() }
        return true
    }

    func refocus() {
        guard let island else { return }
        NSApp.activate()
        island.makeKeyAndOrderFront(nil)
        island.orderFrontRegardless()
    }

    func dismiss(restoreFocus: Bool = true) {
        guard let window = island else { return }
        let wasKey = window.isKeyWindow
        if let islandCloseObserver { NotificationCenter.default.removeObserver(islandCloseObserver) }
        islandCloseObserver = nil
        if wasKey { window.resignKey() }
        window.contentView = previousContent
        window.sharingType = originalSharing
        window.alphaValue = originalAlpha
        window.privacyPromptMode = false
        BoringViewCoordinator.shared.setPrivacyPromptVisible(false)
        if restoreFocus, wasKey, NSApp.isActive, previousKeyWindow?.isVisible == true {
            previousKeyWindow?.makeKey()
        }
        previousContent = nil
        previousKeyWindow = nil
        island = nil
    }
}

private struct KiyiAppLockPrompt: View {
    @ObservedObject var model: KiyiAppLock
    @Default(.kiyiLanguage) private var language
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            if let request = model.request {
                KiyiAppLockForm(model: model, request: request, reduceMotion: reduceMotion)
                    .frame(width: min(520, geometry.size.width))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .id(request.id)
            }
        }
        .environment(\.locale, Locale(identifier: language))
        .preferredColorScheme(.dark)
        .tint(.effectiveAccent)
    }
}

private struct KiyiAppLockForm: View {
    @ObservedObject var model: KiyiAppLock
    let request: KiyiAppLock.Request
    let reduceMotion: Bool
    @State private var password = ""
    @State private var visible = false
    @FocusState private var focused: Bool

    private var disabled: Bool {
        model.busy || model.savingPassword || model.isConcealing || model.secondsUntilRetry > 0
    }

    private var canSubmit: Bool {
        !disabled && (model.configuration.pinLength?.accepts(password) ?? !password.isEmpty)
    }

    var body: some View {
        let shape = NotchShape(topCornerRadius: 18, bottomCornerRadius: 22)
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield").foregroundStyle(Color.effectiveAccent)
                Text(KiyiL("Uygulama Kilidi")).foregroundStyle(.secondary)
            }
            .font(.system(size: 12, weight: .semibold))
            HStack(alignment: .top, spacing: 13) {
                if let icon = request.icon {
                    Image(nsImage: icon).resizable().scaledToFit().frame(width: 44, height: 44)
                } else {
                    Image(systemName: "lock.shield.fill").font(.system(size: 24)).foregroundStyle(Color.effectiveAccent)
                        .frame(width: 44, height: 44)
                        .background(Color.effectiveAccent.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(request.title).font(.system(size: 23, weight: .semibold)).lineLimit(1)
                    Text(KiyiL(request.detail)).font(.system(size: 13)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            SecureField(KiyiL(model.configuration.pinLength == nil ? "Kıyı parolası" : "Kıyı PIN’i"), text: $password)
                .font(.system(size: 15))
                .textFieldStyle(.plain)
                .padding(12)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(
                        focused ? Color.effectiveAccent.opacity(0.85) : .white.opacity(0.13), lineWidth: 1
                    ).allowsHitTesting(false)
                }
                .focused($focused)
                .defaultFocus($focused, true)
                .onSubmit {
                    if model.configuration.pinLength == nil { submit() }
                }
                .onChange(of: password) { _, value in
                    guard let length = model.configuration.pinLength else { return }
                    password = length.digits(from: value)
                    if length.accepts(password) { submit() }
                }
                .disabled(disabled)

            Text(message)
                .font(.system(size: 11)).foregroundStyle(model.error == nil ? Color.secondary : Color.orange)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 15, alignment: .topLeading)
                .accessibilityHidden(message.isEmpty)

            HStack(spacing: 10) {
                if model.recoveryRequired {
                    Button(KiyiL("Kilit ayarlarını aç")) {
                        model.cancel()
                        SettingsWindowController.shared.showPrivacySettings()
                    }
                    .buttonStyle(.link)
                }
                Spacer()
                Button(KiyiL("Vazgeç")) { model.cancel() }
                    .buttonStyle(.bordered).keyboardShortcut(.cancelAction)
                if model.busy || model.isConcealing {
                    ProgressView().controlSize(.small)
                } else if model.configuration.pinLength == nil {
                    Button(KiyiL(request.icon == nil ? "Onayla" : "Kilidi aç"), action: submit)
                        .buttonStyle(.borderedProminent)
                        .tint(.effectiveAccent)
                        .controlSize(.large)
                        .disabled(!canSubmit)
                }
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 20)
        .padding(.bottom, 20)
        .background { AdaNotchSurface(open: true) }
        .clipShape(shape)
        .background(KiyiInteractionRegion(onHoverChange: { _ in }) { shape.path(in: $0).cgPath })
        .scaleEffect(x: visible ? 1 : 0.84, y: visible ? 1 : 0.76, anchor: .top)
        .opacity(visible ? 1 : 0)
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) { visible = true }
            if !disabled { focused = true }
        }
        .onChange(of: disabled) { _, disabled in if !disabled { focused = true } }
        .onDisappear { password = "" }
    }

    private var message: String {
        if model.secondsUntilRetry > 0 {
            return String(format: KiyiL("Yeniden denemek için %lld sn bekle."), Int64(model.secondsUntilRetry))
        }
        return model.error.map(KiyiL) ?? ""
    }

    private func submit() {
        guard canSubmit else { return }
        let entered = password
        password = ""
        model.submit(entered, for: request.id)
    }
}

struct KiyiAppLockMenu: View {
    @ObservedObject private var model = KiyiAppLock.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { expanded.toggle() }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: model.active ? "lock.shield.fill" : "lock.shield")
                    .frame(width: 18).foregroundStyle(model.active ? Color.effectiveAccent : Color.secondary)
                    Text(KiyiL("Uygulama Kilidi"))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }
                .padding(.horizontal, 10).padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded {
                VStack(alignment: .leading, spacing: 7) {
                    Toggle(KiyiL("Korumayı etkinleştir"), isOn: Binding(get: { model.active }, set: { enabled in
                        dismiss()
                        Task { @MainActor in model.setEnabled(enabled) }
                    }))
                    .toggleStyle(.switch).controlSize(.small)
                    .disabled(!model.configuration.hasPassword || model.configuration.apps.isEmpty)
                    if model.active {
                        Button(KiyiL("Tümünü kilitle")) { dismiss(); model.lockAll() }
                    }
                    Button(KiyiL("Kilit ayarlarını aç")) {
                        dismiss()
                        SettingsWindowController.shared.showPrivacySettings()
                    }
                }
                .buttonStyle(.link)
                .padding(.leading, 36).padding(.trailing, 10).padding(.bottom, 5)
                .transition(.opacity)
            }
        }
    }
}

struct KiyiAppLockSettings: View {
    @ObservedObject private var model = KiyiAppLock.shared
    @State private var editor: PasswordEditor?
    @State private var chooserError = false

    private enum PasswordEditor: String, Identifiable {
        case set, change, recover
        var id: Self { self }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Toggle(KiyiL("Korumayı etkinleştir"), isOn: Binding(get: { model.active }, set: model.setEnabled))
                .disabled(!model.configuration.hasPassword || model.configuration.apps.isEmpty)
            Picker(KiyiL("Yeniden kilitle"), selection: Binding(get: {
                model.configuration.effectiveRelock
            }, set: model.changeRelock)) {
                ForEach(KiyiAppRelockMode.allCases) { mode in
                    Text(KiyiL(mode.title)).tag(mode)
                }
            }
            Text(KiyiL("Süre, uygulamadan ayrılınca başlar. Uyku ve ekran kilidi korumayı hemen devreye alır."))
                .font(.callout).foregroundStyle(.secondary)
            if let issue = model.privacyIssue {
                Label(KiyiL(issue), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
            Text(KiyiL("Kıyı, seçtiğin uygulamaları gizler ve açarken kendi parolasını sorar. Bu özellik uygulama verilerini şifrelemez."))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

            Divider()
            HStack {
                Text(KiyiL("Kilitli uygulamalar")).font(.headline)
                Spacer()
                Button(action: chooseApps) { Label(KiyiL("Uygulama ekle"), systemImage: "plus") }
            }
            if model.configuration.apps.isEmpty {
                Text(KiyiL("Korumak istediğin uygulamaları seç.")).foregroundStyle(.secondary)
            }
            ForEach(model.configuration.apps) { app in
                HStack(spacing: 9) {
                    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable().frame(width: 24, height: 24)
                    } else {
                        Image(systemName: "app").frame(width: 24, height: 24)
                    }
                    Text(app.name).lineLimit(1)
                    Spacer()
                    Button {
                        model.updateSelection(model.configuration.apps.filter { $0.id != app.id })
                    } label: {
                        Image(systemName: "minus.circle").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless).accessibilityLabel(KiyiL("Listeden kaldır"))
                }
            }
            if chooserError {
                Text(KiyiL("Seçilen öğeler arasında eklenebilecek bir uygulama yok."))
                    .foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Button(KiyiL(model.configuration.hasPassword ? "Parolayı değiştir" : "Kıyı parolası oluştur")) {
                    editor = model.configuration.hasPassword ? .change : .set
                }
                Button(KiyiL("Parolayı yenile")) { editor = .recover }.buttonStyle(.link)
                Spacer()
                if model.active { Button(KiyiL("Tümünü kilitle")) { model.lockAll() } }
            }
        }
        .sheet(item: $editor) { mode in
            KiyiAppLockPasswordEditor(model: model, changing: mode == .change, recovering: mode == .recover)
        }
    }

    private func chooseApps() {
        chooserError = false
        let panel = NSOpenPanel()
        panel.title = KiyiL("Uygulama ekle")
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = false
        let selected: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK else { return }
            let apps = panel.urls.compactMap(KiyiProtectedApp.init(url:))
            chooserError = apps.isEmpty
            if !apps.isEmpty {
                DispatchQueue.main.async { model.updateSelection(model.configuration.apps + apps) }
            }
        }
        if let settings = SettingsWindowController.shared.window {
            panel.beginSheetModal(for: settings, completionHandler: selected)
        } else { panel.begin(completionHandler: selected) }
    }
}

private struct KiyiAppLockPasswordEditor: View {
    @ObservedObject var model: KiyiAppLock
    let changing: Bool
    let recovering: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var showError = false
    @State private var length: KiyiAppLockPINLength = .six

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(KiyiL(recovering ? "Parolayı yenile" : changing ? "Parolayı değiştir" : "Kıyı parolası oluştur"),
                  systemImage: "lock.shield").font(.title3.weight(.semibold))
            Text(KiyiL(recovering ? "Sahipliği macOS doğruladıktan sonra yeni Kıyı parolan kaydedilir."
                                  : "Yalnızca Kıyı için ayrı bir parola seç."))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if changing { SecureField(KiyiL("Mevcut Kıyı parolası"), text: $current) }
            Picker(KiyiL("PIN uzunluğu"), selection: $length) {
                ForEach(KiyiAppLockPINLength.allCases) { option in
                    Text(String(format: KiyiL("%lld hane"), Int64(option.rawValue))).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .onAppear { length = model.configuration.pinLength ?? .six }
            .onChange(of: length) { _, _ in password = ""; confirmation = "" }
            SecureField(KiyiL("Yeni Kıyı PIN’i"), text: $password)
                .onChange(of: password) { _, value in password = length.digits(from: value) }
            SecureField(KiyiL("Yeni PIN’i tekrar gir"), text: $confirmation)
                .onChange(of: confirmation) { _, value in confirmation = length.digits(from: value) }
            if showError, let error = model.passwordError { Text(KiyiL(error)).foregroundStyle(.red) }
            HStack {
                if model.savingPassword { ProgressView().controlSize(.small) }
                Spacer()
                Button(KiyiL("Vazgeç")) { dismiss() }.keyboardShortcut(.cancelAction)
                    .disabled(model.savingPassword)
                Button(KiyiL("Kaydet"), action: save).keyboardShortcut(.defaultAction)
                    .disabled(!length.accepts(password) || !length.accepts(confirmation)
                              || (changing && current.isEmpty) || model.savingPassword)
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(24).frame(width: 435)
        .interactiveDismissDisabled(model.savingPassword)
    }

    private func save() {
        let proposed = password
        let repeated = confirmation
        let old = current
        let pinLength = length
        current = ""
        password = ""
        confirmation = ""
        showError = true
        Task { @MainActor in
            if await model.savePassword(proposed, confirmation: repeated, current: old,
                                        recovering: recovering, pinLength: pinLength) {
                dismiss()
            }
        }
    }
}
