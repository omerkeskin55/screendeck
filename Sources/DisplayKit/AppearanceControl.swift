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
    // Durumu okunamayan anahtar gizlenir: bilinmeyen durumu "kapalı" diye göstermek yanlış olur.
    AppearanceVisibility(trueTone: hasBuiltInDisplay && trueTone?.isSupported == true && trueTone?.isEnabled() != nil,
                         nightShift: nightShift?.isSupported == true && nightShift?.isEnabled() != nil)
}

/// `CBBlueLightClient` durum yapısında ilk üç bayt BOOL bayraklarıdır ({active, enabled, sunSchedulePermitted});
/// ikincisi "etkin"dir. Yapı kısaysa ya da bu baytlar 0/1 değilse (düzen değişmiş) `nil` döner.
public func decodeNightShiftEnabled(_ status: [UInt8]) -> Bool? {
    guard status.count >= 2, status.prefix(3).allSatisfy({ $0 <= 1 }) else { return nil }
    return status[1] != 0
}

/// Doğrulanmış çalışma zamanı tip kodlamaları (arm64, bu macOS). Farklıysa Night Shift gizlenir.
public func nightShiftEncodingsAreKnown(status: String?, setEnabled: String?) -> Bool {
    status == "B24@0:8^{?=BBBi{?={?=ii}{?=ii}}QB}16" && setEnabled == "B20@0:8B16"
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

    /// Yöntemler yalnızca tip kodlamaları bilinen düzenle eşleşirse döner (yanlış IMP dönüşümüne karşı).
    private func knownMethods() -> (target: NSObject, status: Method, set: Method)? {
        guard let c = client,
              let status = class_getInstanceMethod(type(of: c), NSSelectorFromString("getBlueLightStatus:")),
              let set = class_getInstanceMethod(type(of: c), NSSelectorFromString("setEnabled:")),
              nightShiftEncodingsAreKnown(status: method_getTypeEncoding(status).map { String(cString: $0) },
                                          setEnabled: method_getTypeEncoding(set).map { String(cString: $0) })
        else { return nil }
        return (c, status, set)
    }

    public func isEnabled() -> Bool? {
        guard let m = knownMethods() else { return nil }
        let fn = unsafeBitCast(method_getImplementation(m.status), to: StatusFn.self)
        var buffer = [UInt8](repeating: 0, count: 256)
        guard buffer.withUnsafeMutableBytes({ fn(m.target, NSSelectorFromString("getBlueLightStatus:"), $0.baseAddress!) }) else { return nil }
        return decodeNightShiftEnabled(buffer)
    }

    @discardableResult
    public func setEnabled(_ on: Bool) -> Bool {
        guard let m = knownMethods() else { return false }
        let fn = unsafeBitCast(method_getImplementation(m.set), to: SetFn.self)
        guard fn(m.target, NSSelectorFromString("setEnabled:"), on) else { return false }
        return isEnabled() == on
    }
}
