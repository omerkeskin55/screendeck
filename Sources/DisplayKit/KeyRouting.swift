import Foundation

public enum MediaKey { case brightnessUp, brightnessDown, volumeUp, volumeDown, mute }

public struct DisplayRef: Equatable {
    public let key: String
    public let isBuiltIn: Bool
    public let supported: Set<Control>
    public init(key: String, isBuiltIn: Bool, supported: Set<Control>) {
        self.key = key
        self.isBuiltIn = isBuiltIn
        self.supported = supported
    }
}

public enum KeyAction: Equatable {
    case passThrough
    case adjust(displayKey: String, control: Control, direction: Int)
    case toggleMute(displayKey: String)
}

/// Parlaklık tuşları imlecin olduğu harici ekranı, ses tuşları çıkış cihazı olan harici ekranı ayarlar.
/// Dahili ekran ve ekran olmayan çıkışlar sistemin kendi davranışına bırakılır.
public func routeKey(_ key: MediaKey, cursorDisplay: DisplayRef?, audioOutputDisplay: DisplayRef?) -> KeyAction {
    switch key {
    case .brightnessUp, .brightnessDown:
        guard let d = cursorDisplay, !d.isBuiltIn, d.supported.contains(.brightness) else { return .passThrough }
        return .adjust(displayKey: d.key, control: .brightness, direction: key == .brightnessUp ? 1 : -1)
    case .volumeUp, .volumeDown:
        guard let d = audioOutputDisplay, d.supported.contains(.volume) else { return .passThrough }
        return .adjust(displayKey: d.key, control: .volume, direction: key == .volumeUp ? 1 : -1)
    case .mute:
        guard let d = audioOutputDisplay, d.supported.contains(.volume) else { return .passThrough }
        return .toggleMute(displayKey: d.key)
    }
}

/// Klavye adımı: ekranın en büyük değerinin 1/16'sı (en az 1).
public func stepSize(max: Int) -> Int {
    Swift.max(1, Int((Double(max) / 16).rounded()))
}
