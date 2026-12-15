import Foundation

public enum Control: String, Codable, CaseIterable {
    case brightness, contrast, volume, softDim
}

public struct ControlValue: Equatable {
    public var current: Int
    public var max: Int
    public init(current: Int, max: Int) {
        self.current = current
        self.max = max
    }
}

public struct DisplayIdentity: Hashable, Codable {
    public let vendor: UInt32
    public let model: UInt32
    public let serial: UInt32

    public init(vendor: UInt32, model: UInt32, serial: UInt32) {
        self.vendor = vendor
        self.model = model
        self.serial = serial
    }

    public var key: String { "\(vendor)-\(model)-\(serial)" }
}

public protocol DisplayBackend: AnyObject {
    var supported: Set<Control> { get }
    func read(_ c: Control) throws -> ControlValue
    func write(_ c: Control, _ value: Int) throws
}
