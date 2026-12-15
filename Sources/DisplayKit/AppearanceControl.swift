import Foundation
import ObjectiveC

/// Apple'ın True Tone / Night Shift ayarları gibi aç-kapat anahtarları.
public protocol AppearanceControl: AnyObject {
    var isSupported: Bool { get }
    /// Okunamazsa `nil`.
    func isEnabled() -> Bool?
    /// Yazar, geri okuyarak doğrular; başarıyı döner.
    @discardableResult func setEnabled(_ on: Bool) -> Bool
}

public struct AppearanceVisibility: Equatable {
    public let trueTone: Bool
    public let nightShift: Bool
    public init(trueTone: Bool, nightShift: Bool) {
        self.trueTone = trueTone
        self.nightShift = nightShift
    }
}

/// Hangi anahtarların menüde gösterileceği: desteklenmeyen ya da bulunamayan özellik gizlenir,
/// True Tone ayrıca yalnızca dahili ekran varken gösterilir.
public func appearanceVisibility(trueTone: AppearanceControl?, nightShift: AppearanceControl?,
                                 hasBuiltInDisplay: Bool) -> AppearanceVisibility {
    AppearanceVisibility(trueTone: hasBuiltInDisplay && trueTone?.isSupported == true,
                         nightShift: nightShift?.isSupported == true)
}

/// `CBBlueLightClient` durum yapısında ikinci bayt "etkin" bayrağıdır. Kısa yapıda `nil`.
public func decodeNightShiftEnabled(_ status: [UInt8]) -> Bool? {
    status.count >= 2 ? status[1] != 0 : nil
}

/// `CoreBrightness` özel çatısı çalışma anında yüklenir; yoksa istemciler `nil` olur.
private enum CoreBrightness {
    private static let loaded = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW) != nil

    static func makeClient(_ className: String) -> NSObject? {
        guard loaded, let cls = NSClassFromString(className) as? NSObject.Type else { return nil }
        return cls.init()
    }

    /// Özelliği olmayan anahtarı KVC ile okumak istisna fırlatır; önce `responds` ile korunur.
    static func bool(_ client: NSObject, _ key: String) -> Bool? {
        guard client.responds(to: Selector(key)) else { return nil }
        return (client.value(forKey: key) as? NSNumber)?.boolValue
    }
}

public final class TrueToneControl: AppearanceControl {
    private let client = CoreBrightness.makeClient("CBTrueToneClient")
    public init() {}

    public var isSupported: Bool {
        guard let c = client else { return false }
        return CoreBrightness.bool(c, "supported") == true && CoreBrightness.bool(c, "available") == true
    }

    public func isEnabled() -> Bool? { client.flatMap { CoreBrightness.bool($0, "enabled") } }

    @discardableResult
    public func setEnabled(_ on: Bool) -> Bool {
        guard let c = client, c.responds(to: Selector("setEnabled:")) else { return false }
        c.setValue(on, forKey: "enabled")
        return isEnabled() == on
    }
}

public final class NightShiftControl: AppearanceControl {
    private typealias StatusFn = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
    private typealias SetFn = @convention(c) (AnyObject, Selector, Bool) -> Bool

    private let client = CoreBrightness.makeClient("CBBlueLightClient")
    public init() {}

    public var isSupported: Bool {
        guard let c = client else { return false }
        return CoreBrightness.bool(c, "supported") == true && isEnabled() != nil
    }

    public func isEnabled() -> Bool? {
        guard let c = client else { return nil }
        let sel = NSSelectorFromString("getBlueLightStatus:")
        guard let method = class_getInstanceMethod(type(of: c), sel) else { return nil }
        let fn = unsafeBitCast(method_getImplementation(method), to: StatusFn.self)
        var buffer = [UInt8](repeating: 0, count: 64)
        guard buffer.withUnsafeMutableBytes({ fn(c, sel, $0.baseAddress!) }) else { return nil }
        return decodeNightShiftEnabled(buffer)
    }

    @discardableResult
    public func setEnabled(_ on: Bool) -> Bool {
        guard let c = client else { return false }
        let sel = NSSelectorFromString("setEnabled:")
        guard let method = class_getInstanceMethod(type(of: c), sel) else { return false }
        let fn = unsafeBitCast(method_getImplementation(method), to: SetFn.self)
        guard fn(c, sel, on) else { return false }
        return isEnabled() == on
    }
}
