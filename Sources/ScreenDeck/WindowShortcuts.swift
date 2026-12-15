import Carbon.HIToolbox
import DisplayKit

/// Tek kaynak: hem kısayol kaydı hem menüdeki liste buradan gelir, böylece ikisi hiç ayrışmaz.
struct WindowShortcut: Identifiable {
    enum Action {
        case snap(Snap)
        case display(forward: Bool)
    }

    let title: String
    let keyCode: Int
    let label: String        // ör. "⌃⌥←"
    let extraModifiers: Int  // ⌃⌥'ye ek (⌘ gibi)
    let action: Action
    var id: String { label }

    var modifiers: Int { controlKey | optionKey | extraModifiers }

    static let all: [WindowShortcut] = [
        .init(title: "Sol yarım", keyCode: kVK_LeftArrow, label: "⌃⌥←", extraModifiers: 0, action: .snap(.leftHalf)),
        .init(title: "Sağ yarım", keyCode: kVK_RightArrow, label: "⌃⌥→", extraModifiers: 0, action: .snap(.rightHalf)),
        .init(title: "Üst yarım", keyCode: kVK_UpArrow, label: "⌃⌥↑", extraModifiers: 0, action: .snap(.topHalf)),
        .init(title: "Alt yarım", keyCode: kVK_DownArrow, label: "⌃⌥↓", extraModifiers: 0, action: .snap(.bottomHalf)),
        .init(title: "Sol üst", keyCode: kVK_ANSI_U, label: "⌃⌥U", extraModifiers: 0, action: .snap(.topLeft)),
        .init(title: "Sağ üst", keyCode: kVK_ANSI_I, label: "⌃⌥I", extraModifiers: 0, action: .snap(.topRight)),
        .init(title: "Sol alt", keyCode: kVK_ANSI_J, label: "⌃⌥J", extraModifiers: 0, action: .snap(.bottomLeft)),
        .init(title: "Sağ alt", keyCode: kVK_ANSI_K, label: "⌃⌥K", extraModifiers: 0, action: .snap(.bottomRight)),
        .init(title: "Sol üçte bir", keyCode: kVK_ANSI_D, label: "⌃⌥D", extraModifiers: 0, action: .snap(.leftThird)),
        .init(title: "Orta üçte bir", keyCode: kVK_ANSI_F, label: "⌃⌥F", extraModifiers: 0, action: .snap(.centerThird)),
        .init(title: "Sağ üçte bir", keyCode: kVK_ANSI_G, label: "⌃⌥G", extraModifiers: 0, action: .snap(.rightThird)),
        .init(title: "Sol üçte iki", keyCode: kVK_ANSI_E, label: "⌃⌥E", extraModifiers: 0, action: .snap(.leftTwoThirds)),
        .init(title: "Sağ üçte iki", keyCode: kVK_ANSI_T, label: "⌃⌥T", extraModifiers: 0, action: .snap(.rightTwoThirds)),
        .init(title: "Tam ekran", keyCode: kVK_Return, label: "⌃⌥↩", extraModifiers: 0, action: .snap(.maximize)),
        .init(title: "Ortala", keyCode: kVK_ANSI_C, label: "⌃⌥C", extraModifiers: 0, action: .snap(.center)),
        .init(title: "Sonraki ekran", keyCode: kVK_RightArrow, label: "⌃⌥⌘→", extraModifiers: cmdKey, action: .display(forward: true)),
        .init(title: "Önceki ekran", keyCode: kVK_LeftArrow, label: "⌃⌥⌘←", extraModifiers: cmdKey, action: .display(forward: false)),
    ]
}
