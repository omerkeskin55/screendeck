import SwiftUI
import DisplayKit

/// Rectangle'ın kısayol penceresi gibi: ad, yerleşimin küçük resmi, tuşlar. Gruplar arasında boşluk.
struct ShortcutList: View {
    let conflicts: [String]

    private static let groups: [[WindowShortcut]] = {
        let all = WindowShortcut.all
        // Tablodaki sırayla: yarımlar, çeyrekler, üçte birler, tam ekran/ortala, ekranlar.
        return [4, 4, 5, 2, 2].reduce(into: (start: 0, groups: [[WindowShortcut]]())) { acc, count in
            acc.groups.append(Array(all.dropFirst(acc.start).prefix(count)))
            acc.start += count
        }.groups
    }()

    var body: some View {
        VStack(spacing: 14) {
            ForEach(Self.groups.indices, id: \.self) { index in
                VStack(spacing: 4) {
                    ForEach(Self.groups[index]) { row($0) }
                }
            }
        }
    }

    private func row(_ shortcut: WindowShortcut) -> some View {
        let conflict = conflicts.contains(shortcut.label)
        return HStack(spacing: 10) {
            Text(shortcut.title)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .trailing)
            SnapIcon(action: shortcut.action)
            Text(shortcut.label)
                .font(.callout)
                .foregroundStyle(conflict ? Color.orange : Color.primary)
                .frame(width: 130, height: 22)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .help(conflict ? "Bu kısayolu başka bir uygulama almış" : "")
    }
}

private struct SnapIcon: View {
    let action: WindowShortcut.Action
    private let size = CGSize(width: 22, height: 15)

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 2).fill(.quaternary)
            switch action {
            case .snap(let snap):
                let unit = snap.unit
                Rectangle()
                    .fill(.secondary)
                    .frame(width: unit.width * size.width, height: unit.height * size.height)
                    .offset(x: unit.x * size.width, y: unit.y * size.height)
            case .display(let forward):
                Image(systemName: forward ? "chevron.right" : "chevron.left")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: size.width, height: size.height)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}
