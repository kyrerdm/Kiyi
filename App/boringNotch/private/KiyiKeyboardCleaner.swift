import AppKit
import ApplicationServices
import Combine
import SwiftUI

/// Never records key values. A deadline is checked in the callback too, so a
/// delayed UI timer cannot leave the keyboard blocked indefinitely.

@MainActor final class KiyiKeyboardCleaner: ObservableObject {
    static let shared=KiyiKeyboardCleaner()
    @Published private(set) var active=false
    @Published private(set) var remaining=0
    @Published private(set) var errorKey:String?
    private var timer:Timer?
    private var generation=UUID()
    private var inFlight=false
    private var clientDeadline:TimeInterval=0
    private init() {}
    func start() {send(1)}
    func stop() {send(0)}
    private func send(_ command:Int) {
        let token=UUID();generation=token
        Task { [weak self] in
            let result=await XPCHelperClient.shared.keyboardCleaning(command:command)
            guard let self,self.generation==token else {return}
            if command==1 && result>0 {self.clientDeadline=ProcessInfo.processInfo.systemUptime+Double(result)+1}
            self.apply(result)
            if command==1 && result<0 {self.showError()}
            if result == -1 && command==1 {XPCHelperClient.shared.requestAccessibilityAuthorization()}
        }
    }
    private func showError() {
        guard let errorKey else {return}
        let alert=NSAlert();alert.messageText=KiyiL("Klavye temizle");alert.informativeText=KiyiL(errorKey)
        if errorKey == "Klavye temizleme için Erişilebilirlik izni gerekli." {alert.addButton(withTitle:KiyiL("İzin ayarlarını aç"))}
        alert.addButton(withTitle:KiyiL("Tamam"))
        let completion:(NSApplication.ModalResponse)->Void = {response in
            if alert.buttons.count>1 && response == .alertFirstButtonReturn {
                NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            }
        }
        if let window=NSApp.keyWindow,window.attachedSheet==nil {alert.beginSheetModal(for:window,completionHandler:completion)}
        else {completion(alert.runModal())}
    }
    private func apply(_ result:Int) {
        remaining=max(0,result);active=result>0
        errorKey=result == -1 ? "Klavye temizleme için Erişilebilirlik izni gerekli." : result == -2 ? "macOS klavye temizleme modunu başlatamadı." : nil
        if active && timer==nil {
            timer=Timer.scheduledTimer(withTimeInterval:0.5,repeats:true) { [weak self] _ in
                Task { @MainActor in
                    guard let self else {return}
                    if ProcessInfo.processInfo.systemUptime>=self.clientDeadline {self.apply(0);return}
                    guard !self.inFlight else {return}
                    self.inFlight=true
                    let token=self.generation
                    let result=await XPCHelperClient.shared.keyboardCleaning(command:2)
                    self.inFlight=false
                    if self.generation==token {self.apply(result)}
                }
            }
        } else if !active {timer?.invalidate();timer=nil}
    }
}

struct KiyiKeyboardCleaningMenu: View {
    @ObservedObject private var cleaner=KiyiKeyboardCleaner.shared
    var body:some View {
        VStack(alignment:.leading,spacing:7) {
            Button {if cleaner.active {cleaner.stop()} else {cleaner.start()}} label: {
                HStack(spacing:10) {
                    Image(systemName:cleaner.active ? "keyboard.badge.eye" : "keyboard").frame(width:18)
                    Text(KiyiL(cleaner.active ? "Temizlemeyi bitir" : "Klavye temizle"))
                    Spacer(minLength:4)
                    if cleaner.active {Text("\(cleaner.remaining) s").monospacedDigit()}
                }.font(.system(size:13)).padding(10).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if cleaner.active {
                Text(KiyiL("Klavye 60 saniye kapalı. Fareyle bitirebilirsin."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            if let error=cleaner.errorKey {
                Text(KiyiL(error)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                Button(KiyiL("İzin ayarlarını aç")) {
                    NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }.buttonStyle(.link)
            }
        }
    }
}
