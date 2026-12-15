import Foundation

public protocol DDCTransport: AnyObject {
    func write(_ bytes: [UInt8]) throws
    func read(count: Int) throws -> [UInt8]
}

public final class DDCDevice {
    private let transport: DDCTransport
    private let sleep: (UInt32) -> Void
    /// DDC komutları arasında en az 50 ms beklenir.
    private static let gap: UInt32 = 50_000
    private static let attempts = 4

    public init(transport: DDCTransport, sleep: @escaping (UInt32) -> Void = { usleep($0) }) {
        self.transport = transport
        self.sleep = sleep
    }

    public func get(_ code: VCP) throws -> ControlValue {
        for _ in 1...Self.attempts {
            sleep(Self.gap)
            do {
                try transport.write(DDCProtocol.getRequest(code.rawValue))
                sleep(Self.gap)
                let reply = try transport.read(count: 12)
                return try DDCProtocol.parseGetReply(reply, expecting: code.rawValue)
            } catch DDCError.unsupported {
                throw DDCError.unsupported
            } catch {
                continue
            }
        }
        throw DDCError.unresponsive
    }

    public func set(_ code: VCP, _ value: Int) throws {
        sleep(Self.gap)
        try transport.write(DDCProtocol.setRequest(code.rawValue, value: value))
        sleep(Self.gap)
    }
}
