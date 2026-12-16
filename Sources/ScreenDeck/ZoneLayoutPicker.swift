import SwiftUI
import DisplayKit

/// Bölge düzeni seçimi: her düzen küçük bir ekran resmi olarak görünür, tıklanan seçilir.
struct ZoneLayoutPicker: View {
    @Binding var selection: ZoneLayout

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(ZoneLayout.allCases, id: \.self) { layout in
                Button { selection = layout } label: { tile(layout) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(layout.title)
                    .accessibilityAddTraits(selection == layout ? .isSelected : [])
            }
        }
    }

    private func tile(_ layout: ZoneLayout) -> some View {
        let selected = selection == layout
        return VStack(spacing: 4) {
            ZoneThumbnail(zones: layout.zones, selected: selected)
            Text(layout.title)
                .font(.caption2)
                .foregroundStyle(selected ? Color.primary : Color.secondary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

private struct ZoneThumbnail: View {
    let zones: [UnitRect]
    let selected: Bool
    private let size = CGSize(width: 56, height: 36)

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(zones.indices, id: \.self) { index in
                let rect = windowFrame(for: zones[index], in: CGRect(origin: .zero, size: size))
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.55) : Color.secondary.opacity(0.35))
                    .frame(width: rect.width - 2, height: rect.height - 2)
                    .offset(x: rect.minX + 1, y: rect.minY + 1)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .padding(2)
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
            .stroke(selected ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: selected ? 2 : 1))
    }
}
