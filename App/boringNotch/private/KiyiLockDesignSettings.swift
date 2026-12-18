import SwiftUI
import Defaults

struct KiyiLockDesignSettings: View {
    @Default(.kiyiLockPlayerStyle) private var player
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Oynatıcı tasarımı", selection: $player) {
                Text("Klasik").tag("classic")
                Text("Cam").tag("glass")
                Text("Matris").tag("matrix")
            }
            if player == "matrix" { KiyiMatrixSettings() }
            Text("Parola ve Touch ID alanı macOS tarafından yönetilir. Kıyı bu alanı değiştirmez.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
