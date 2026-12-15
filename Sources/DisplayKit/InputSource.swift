import Foundation

/// DDC giriş kaynağı kodları (VCP 0x60). Ekranlar farklı kodlar kullanabilir; bilinmeyenler ham kodla gösterilir.
public enum InputSource: Int, CaseIterable {
    case displayPort1 = 0x0F
    case displayPort2 = 0x10
    case hdmi1 = 0x11
    case hdmi2 = 0x12
    case usbC = 0x1B

    public var title: String {
        switch self {
        case .displayPort1: return "DisplayPort 1"
        case .displayPort2: return "DisplayPort 2"
        case .hdmi1: return "HDMI 1"
        case .hdmi2: return "HDMI 2"
        case .usbC: return "USB-C"
        }
    }

    public static func title(forCode code: Int) -> String {
        InputSource(rawValue: code)?.title ?? String(format: "Giriş 0x%02X", code)
    }
}

/// Giriş kaynağını okuyup yazabilen arka uç. Bilerek `Control` değildir: ön ayarlara ve geri yüklemeye
/// girerse ekranın girişini kendiliğinden değiştirebilirdi.
public protocol InputSourceBackend: AnyObject {
    func readInput() throws -> Int
    func writeInput(_ value: Int) throws
}
