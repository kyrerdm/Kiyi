import SwiftUI
import Defaults

struct KiyiDesignPicker: View {
    @Default(.kiyiDesign) private var selected
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 14)], spacing: 14) {
            option("classic", name: "Klasik", detail: "Kompakt kapak, tanıdık Kıyı düzeni.")
            option("flow", name: "Akış", detail: "Büyük kapak, yatay oynatıcı ve yumuşak geçişler.")
        }
    }
    private func option(_ value: String, name: String, detail: String) -> some View {
        Button { selected = value } label: {
            VStack(alignment: .leading, spacing: 12) {
                KiyiDesignMiniature(flow: value == "flow")
                HStack {
                    Text(KiyiL(name)).font(.headline)
                    Spacer()
                    Image(systemName: selected == value ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected == value ? Color.effectiveAccent : .secondary)
                }
                Text(KiyiL(detail)).font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(selected == value ? Color.effectiveAccent : Color.primary.opacity(0.1), lineWidth: selected == value ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).accessibilityLabel(KiyiL(name))
            .accessibilityAddTraits(selected == value ? .isSelected : [])
    }
}
