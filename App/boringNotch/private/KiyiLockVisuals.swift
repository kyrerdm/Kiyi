import SwiftUI

struct KiyiLockGlassSurface: View {
    var darkness: Double
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        shape.fill(.black.opacity(0.08 + min(1, max(0, darkness)) * 0.20))
        .overlay(shape.fill(LinearGradient(colors: [.white.opacity(0.08), .clear, .black.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.08), .white.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.65))
        .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
    }
}
