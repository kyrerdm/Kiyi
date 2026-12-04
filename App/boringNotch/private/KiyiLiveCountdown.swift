import AppKit
import SwiftUI
import Defaults

@MainActor final class KiyiLiveCountdown: ObservableObject {
    static let shared = KiyiLiveCountdown()
    @Published private(set) var state = KiyiCountdownState()
    @Published private(set) var now = Date()
    @Published private(set) var finished = false
    private var timer: Timer?
    private var finishTask: Task<Void, Never>?
    private let storageKey = "kiyiCountdownState"

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(KiyiCountdownState.self, from: data) {
            state = decoded
            state.validate()
            _ = state.expire(at: now) // An old timer must not produce a startup notification.
            persist(); schedule()
        }
    }
    var visible: Bool { state.isActive || finished }
    var text: String {
        let seconds = Int(ceil(state.remaining(at: now)))
        if seconds >= 3600 { return String(format: "%d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60) }
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
    func start(minutes: Int) {
        finishTask?.cancel(); finished = false; now = Date()
        state.start(seconds: Double(minutes) * 60, at: now)
        persist(); schedule()
    }
    func togglePause() {
        now = Date()
        if state.isRunning { state.pause(at: now) } else { state.resume(at: now) }
        persist(); schedule()
    }
    func stop() {
        finishTask?.cancel(); finished = false; state.stop(); persist(); schedule()
    }
    private func persist() { UserDefaults.standard.set(try? JSONEncoder().encode(state), forKey: storageKey) }
    private func schedule() {
        timer?.invalidate(); timer = nil
        guard state.isRunning else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }
    private func tick() {
        now = Date()
        if state.expire(at: now) {
            finished = true; persist(); schedule()
            finishTask = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                self?.finished = false
            }
        }
    }
}

struct KiyiCountdownIsland: View {
    @ObservedObject private var countdown = KiyiLiveCountdown.shared
    @ObservedObject private var music = MusicManager.shared
    @EnvironmentObject private var vm: BoringViewModel
    var body: some View {
        HStack(spacing: 8) {
            Group {
                if !music.isPlayerIdle {
                    Image(nsImage: music.albumArt).resizable().scaledToFill()
                        .frame(width: 22, height: 22).clipShape(RoundedRectangle(cornerRadius: 5))
                } else { Image(systemName: "timer").font(.system(size: 16)) }
            }.frame(width: 28)
            Color.clear.frame(width: max(0, vm.closedNotchSize.width - 20))
            Button { if countdown.state.isActive { countdown.togglePause() } } label: {
                HStack(spacing: 6) {
                    ZStack {
                        Circle().stroke(.orange.opacity(0.2), lineWidth: 2)
                        Circle().trim(from: 0, to: countdown.state.fraction(at: countdown.now))
                            .stroke(.orange, style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90))
                        Image(systemName: countdown.finished ? "checkmark" : countdown.state.isRunning ? "timer" : "pause.fill")
                            .font(.system(size: 7, weight: .bold))
                    }.frame(width: 16, height: 16)
                    Text(countdown.text).font(.system(size: 11, weight: .semibold).monospacedDigit())
                }.frame(width: 84)
            }.buttonStyle(.plain).foregroundStyle(.orange)
                .help(KiyiL(countdown.state.isRunning ? "Zamanlayıcıyı duraklat" : "Zamanlayıcıyı sürdür"))
                .contextMenu { Button("Zamanlayıcıyı bitir") { countdown.stop() } }
        }.frame(height: vm.effectiveClosedNotchHeight)
    }
}

struct KiyiCountdownSettings: View {
    @ObservedObject private var countdown = KiyiLiveCountdown.shared
    @Default(.kiyiTimerIslandEnabled) private var enabled
    @State private var minutes = 25
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle("Geri sayımı adada göster", isOn: $enabled)
            Text("Müzikle birlikte küçük bir canlı gösterge. Düğmeye dokunarak duraklatabilir veya sürdürebilirsin.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Stepper(value: $minutes, in: 1...180) { Text(String(format: KiyiL("Süre: %lld dakika"), Int64(minutes))) }
            HStack {
                Button("5 dk") { countdown.start(minutes: 5) }
                Button("15 dk") { countdown.start(minutes: 15) }
                Button("25 dk") { countdown.start(minutes: 25) }
                Spacer()
                Button("Başlat") { countdown.start(minutes: minutes) }.buttonStyle(.borderedProminent)
            }.buttonStyle(.bordered)
            if countdown.state.isActive {
                HStack {
                    Text(countdown.text).font(.system(.title2, design: .rounded).monospacedDigit())
                    Spacer()
                    Button(KiyiL(countdown.state.isRunning ? "Duraklat" : "Sürdür")) { countdown.togglePause() }
                    Button("Bitir") { countdown.stop() }
                }
            }
        }
    }
}
