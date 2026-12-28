import AppKit
import Defaults
import SwiftUI
import UniformTypeIdentifiers

private final class KiyiPasswordPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class KiyiAppLockWindow: NSObject, NSWindowDelegate {
    private var panel: KiyiPasswordPanel?
    private var shields: [NSPanel] = []
    private weak var previousKeyWindow: NSWindow?
    private weak var model: KiyiAppLock?

    func coverDisplays() {
        if shields.map(\.frame) != NSScreen.screens.map(\.frame) {
            uncoverDisplays()
            shields = NSScreen.screens.map { screen in
                let shield = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                     backing: .buffered, defer: false, screen: screen)
                shield.setFrame(screen.frame, display: false)
                shield.backgroundColor = .black
                shield.isOpaque = true
                shield.hasShadow = false
                shield.hidesOnDeactivate = false
                shield.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                shield.level = .mainMenu + 4
                shield.isReleasedWhenClosed = false
                shield.isExcludedFromWindowsMenu = true
                return shield
            }
        }
        shields.forEach { $0.orderFrontRegardless() }
    }

    func uncoverDisplays() { shields.forEach { $0.orderOut(nil) } }

    func present(model: KiyiAppLock, takeFocus: Bool) {
        self.model = model
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
                ?? NSScreen.main else { return }
        let width = min(440, screen.frame.width - 32)
        let height: CGFloat = 230
        let top = screen.frame.maxY - max(2, screen.safeAreaInsets.top * 0.15)
        let frame = NSRect(x: screen.frame.midX - width / 2, y: top - height, width: width, height: height)
        if panel?.isVisible != true { previousKeyWindow = NSApp.keyWindow }
        let window = panel ?? makePanel(frame: frame)
        panel = window
        window.setFrame(frame, display: false)
        let _ = kiyiInstallLockContent(KiyiAppLockPrompt(model: model), in: window)
        BoringViewCoordinator.shared.setPrivacyPromptVisible(true)
        if takeFocus { refocus() } else { window.orderFrontRegardless() }
    }

    func refocus() {
        guard let panel else { return }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    func dismiss() {
        let restore = panel?.isKeyWindow == true
        panel?.orderOut(nil)
        panel?.contentView = nil
        BoringViewCoordinator.shared.setPrivacyPromptVisible(false)
        if restore, NSApp.isActive, previousKeyWindow?.isVisible == true { previousKeyWindow?.makeKey() }
        previousKeyWindow = nil
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let model, model.request != nil, !model.busy, !model.isConcealing, !NSApp.isActive else { return }
        model.cancel()
    }

    private func makePanel(frame: CGRect) -> KiyiPasswordPanel {
        let window = KiyiPasswordPanel(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.title = KiyiL("Uygulama Kilidi")
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isMovable = false
        window.isReleasedWhenClosed = false
        window.isExcludedFromWindowsMenu = true
        window.hidesOnDeactivate = false
        window.sharingType = .none
        window.level = .mainMenu + 6
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.delegate = self
        return window
    }
}

private struct KiyiAppLockPrompt: View {
    @ObservedObject var model: KiyiAppLock
    @Default(.kiyiLanguage) private var language
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let request = model.request {
            KiyiAppLockForm(model: model, request: request, reduceMotion: reduceMotion)
                .id(request.id)
                .environment(\.locale, Locale(identifier: language))
                .preferredColorScheme(.dark)
        }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill").foregroundStyle(.teal)
                Text(KiyiL("Uygulama Kilidi")).font(.system(size: 11, weight: .semibold))
                Spacer()
                Button { model.cancel() } label: {
                    Image(systemName: "xmark").frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(KiyiL("Vazgeç"))
                .keyboardShortcut(.cancelAction)
            }
            HStack(spacing: 11) {
                if let icon = request.icon {
                    Image(nsImage: icon).resizable().scaledToFit().frame(width: 35, height: 35)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(request.title).font(.system(size: 21, weight: .semibold)).lineLimit(1)
                    Text(KiyiL(request.detail)).font(.system(size: 12)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 9) {
                SecureField(KiyiL("Kıyı parolası"), text: $password)
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                    .focused($focused)
                    .defaultFocus($focused, true)
                    .onSubmit(submit)
                    .disabled(disabled)
                Button(action: submit) {
                    if model.busy || model.isConcealing { ProgressView().controlSize(.small).frame(minWidth: 54) }
                    else { Text(KiyiL("Onayla")) }
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
                .controlSize(.large)
                .disabled(disabled || password.isEmpty)
            }
            Text(message)
                .font(.system(size: 11)).foregroundStyle(model.error == nil ? Color.secondary : Color.orange)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(message.isEmpty)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 23).padding(.top, 22).padding(.bottom, 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24)
                .fill(Color(red: 0.065, green: 0.085, blue: 0.095))
                .shadow(color: .black.opacity(0.3), radius: 16, y: 5)
        }
        .offset(y: visible ? 0 : -5)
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
        guard !password.isEmpty, !disabled else { return }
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
                        .frame(width: 18).foregroundStyle(model.active ? Color.teal : Color.secondary)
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
            Toggle(KiyiL("Uygulamadan ayrılınca yeniden kilitle"), isOn: Binding(get: {
                model.configuration.relockOnSwitch
            }, set: model.changeRelock))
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

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(KiyiL(recovering ? "Parolayı yenile" : changing ? "Parolayı değiştir" : "Kıyı parolası oluştur"),
                  systemImage: "lock.shield").font(.title3.weight(.semibold))
            Text(KiyiL(recovering ? "Sahipliği macOS doğruladıktan sonra yeni Kıyı parolan kaydedilir."
                                  : "Yalnızca Kıyı için ayrı bir parola seç."))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if changing { SecureField(KiyiL("Mevcut Kıyı parolası"), text: $current) }
            SecureField(KiyiL("Yeni Kıyı parolası"), text: $password)
            SecureField(KiyiL("Yeni parolayı tekrar gir"), text: $confirmation)
            if showError, let error = model.passwordError { Text(KiyiL(error)).foregroundStyle(.red) }
            HStack {
                if model.savingPassword { ProgressView().controlSize(.small) }
                Spacer()
                Button(KiyiL("Vazgeç")) { dismiss() }.keyboardShortcut(.cancelAction)
                    .disabled(model.savingPassword)
                Button(KiyiL("Kaydet"), action: save).keyboardShortcut(.defaultAction)
                    .disabled(password.isEmpty || confirmation.isEmpty || (changing && current.isEmpty) || model.savingPassword)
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
        current = ""
        password = ""
        confirmation = ""
        showError = true
        Task { @MainActor in
            if await model.savePassword(proposed, confirmation: repeated, current: old, recovering: recovering) {
                dismiss()
            }
        }
    }
}
