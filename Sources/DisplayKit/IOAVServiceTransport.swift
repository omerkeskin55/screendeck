import Foundation
import IOKit

/// Belgelenmemiş `IOAVService*` fonksiyonlarını çalışma anında `dlsym` ile bulur.
/// Bulunamazsa `externalServices()` boş döner; uygulama çökmez.
public final class IOAVServiceTransport: DDCTransport {
    private typealias CreateFn = @convention(c) (CFAllocator?, io_service_t) -> UnsafeRawPointer?
    private typealias I2CFn = @convention(c) (UnsafeRawPointer, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn

    private static let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
    private static let create = dlsym(rtldDefault, "IOAVServiceCreateWithService").map { unsafeBitCast($0, to: CreateFn.self) }
    private static let readI2C = dlsym(rtldDefault, "IOAVServiceReadI2C").map { unsafeBitCast($0, to: I2CFn.self) }
    private static let writeI2C = dlsym(rtldDefault, "IOAVServiceWriteI2C").map { unsafeBitCast($0, to: I2CFn.self) }

    private let service: UnsafeRawPointer
    private init(service: UnsafeRawPointer) { self.service = service }

    deinit { Unmanaged<CFTypeRef>.fromOpaque(service).release() }

    public static func externalServices() -> [IOAVServiceTransport] {
        guard let create, readI2C != nil, writeI2C != nil else { return [] }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var result: [IOAVServiceTransport] = []
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            let location = IORegistryEntryCreateCFProperty(entry, "Location" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? String
            if location == "External", let svc = create(kCFAllocatorDefault, entry) {
                result.append(IOAVServiceTransport(service: svc))
            }
        }
        return result
    }

    public func write(_ bytes: [UInt8]) throws {
        guard let fn = Self.writeI2C else { throw DDCError.unresponsive }
        var buffer = bytes
        let rc = buffer.withUnsafeMutableBytes { fn(service, 0x37, 0x51, $0.baseAddress!, UInt32(bytes.count)) }
        if rc != 0 { throw DDCError.transport(rc) }
    }

    public func read(count: Int) throws -> [UInt8] {
        guard let fn = Self.readI2C else { throw DDCError.unresponsive }
        var buffer = [UInt8](repeating: 0, count: count)
        let rc = buffer.withUnsafeMutableBytes { fn(service, 0x37, 0x51, $0.baseAddress!, UInt32(count)) }
        if rc != 0 { throw DDCError.transport(rc) }
        return buffer
    }
}
