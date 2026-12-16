import SwiftUI

/// Liquid Glass (macOS 26+) varsa cam yüzey, yoksa ince materyal kullanır.
extension View {
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 16) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

/// Menünün üstündeki sekmeler.
enum MenuTab: String, CaseIterable {
    case displays, windows, care

    var title: String {
        switch self {
        case .displays: return "Ekranlar"
        case .windows: return "Pencere"
        case .care: return "Bakım"
        }
    }

    var symbol: String {
        switch self {
        case .displays: return "display"
        case .windows: return "rectangle.split.2x1"
        case .care: return "wand.and.sparkles"
        }
    }
}

struct TabStrip: View {
    @Binding var selection: MenuTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(MenuTab.allCases, id: \.self) { tab in
                Button { selection = tab } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol).font(.system(size: 17)).frame(height: 20)
                        Text(tab.title).font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .foregroundStyle(selection == tab ? Color.accentColor : Color.secondary)
                    .background(selection == tab ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Kartların başlık satırı.
struct CardHeader: View {
    let symbol: String
    let title: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Text(title).font(.subheadline.weight(.semibold))
        }
    }
}

/// Anahtar solda, ardından sabit genişlikte simge ve ad: tüm satırlar aynı hizada durur.
struct SwitchRow: View {
    let title: String
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 8) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 20)
            Text(title).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

struct SmallNote: View {
    let text: String
    var warning = false
    init(_ text: String, warning: Bool = false) { self.text = text; self.warning = warning }
    var body: some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(warning ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            .fixedSize(horizontal: false, vertical: true)
    }
}
