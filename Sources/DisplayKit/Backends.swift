import Foundation
import CoreGraphics

/// Harici ekran: parlaklık, kontrast ve ses DDC/CI ile.
public final class DDCBackend: DisplayBackend, InputSourceBackend {
    private let device: DDCDevice
    public let supported: Set<Control>

    public init(device: DDCDevice, supported: Set<Control> = [.brightness, .contrast, .volume]) {
        self.device = device
        self.supported = supported
    }

    private func vcp(_ c: Control) throws -> VCP {
        switch c {
        case .brightness: return .brightness
        case .contrast: return .contrast
        case .volume: return .volume
        case .softDim: throw DDCError.unsupported
        }
    }

    /// Kod alt baytta; bazı ekranlar (ör. Dell) üst baytta aynı kodu tekrarlar (0x1B1B).
    public func readInput() throws -> Int { try device.get(.inputSource).current & 0xFF }
    public func writeInput(_ value: Int) throws { try device.set(.inputSource, value) }

    public func read(_ c: Control) throws -> ControlValue { try device.get(try vcp(c)) }
    public func write(_ c: Control, _ value: Int) throws { try device.set(try vcp(c), value) }
}

/// Dahili ekran parlaklığı: `DisplayServices` (belgelenmemiş) çalışma anında yüklenir.
public final class BuiltInBackend: DisplayBackend {
    private typealias GetFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetFn = @convention(c) (UInt32, Float) -> Int32

    private static let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private static let getFn = handle.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: GetFn.self) }
    private static let setFn = handle.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: SetFn.self) }

    private let displayID: CGDirectDisplayID
    public init(displayID: CGDirectDisplayID) { self.displayID = displayID }

    public var supported: Set<Control> { Self.getFn != nil && Self.setFn != nil ? [.brightness] : [] }

    public func read(_ c: Control) throws -> ControlValue {
        guard c == .brightness, let fn = Self.getFn else { throw DDCError.unsupported }
        var b: Float = 0
        let rc = fn(displayID, &b)
        if rc != 0 { throw DDCError.transport(rc) }
        return ControlValue(current: Int((b * 100).rounded()), max: 100)
    }

    public func write(_ c: Control, _ value: Int) throws {
        guard c == .brightness, let fn = Self.setFn else { throw DDCError.unsupported }
        let rc = fn(displayID, Float(min(max(value, 0), 100)) / 100)
        if rc != 0 { throw DDCError.transport(rc) }
    }
}

/// Ekstra kısma 0 (kapalı) – 80 (en koyu) arasındadır; 80 ekranı %20 ışığa indirir.
public func gammaScale(forDim dim: Int) -> Float {
    1 - Float(min(max(dim, 0), 80)) / 100
}

/// Donanım parlaklığının altına yazılımla (gama tablosuyla) inmek için.
public final class SoftwareDimBackend: DisplayBackend {
    private let displayID: CGDirectDisplayID
    private var current = 0
    public init(displayID: CGDirectDisplayID) { self.displayID = displayID }

    public var supported: Set<Control> { [.softDim] }

    public func read(_ c: Control) throws -> ControlValue {
        guard c == .softDim else { throw DDCError.unsupported }
        return ControlValue(current: current, max: 80)
    }

    public func write(_ c: Control, _ value: Int) throws {
        guard c == .softDim else { throw DDCError.unsupported }
        let dim = min(max(value, 0), 80)
        let s = gammaScale(forDim: dim)
        let rc = CGSetDisplayTransferByFormula(displayID, 0, s, 1, 0, s, 1, 0, s, 1)
        guard rc == .success else { throw DDCError.transport(rc.rawValue) }
        current = dim
    }

    /// Tüm ekranların gamasını sistem ayarlarına döndürür (çıkışta çağrılır).
    public static func restoreAll() { CGDisplayRestoreColorSyncSettings() }
}
