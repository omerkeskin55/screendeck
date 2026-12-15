import XCTest
@testable import DisplayKit

/// Yazılanları ve olay sırasını kaydeden, okuma cevapları senaryolu aktarım.
final class FakeTransport: DDCTransport {
    enum Event: Equatable { case write([UInt8]), read, sleep(UInt32) }
    var events: [Event] = []
    var replies: [Result<[UInt8], DDCError>]
    init(replies: [Result<[UInt8], DDCError>]) { self.replies = replies }

    func write(_ bytes: [UInt8]) throws { events.append(.write(bytes)) }
    func read(count: Int) throws -> [UInt8] {
        events.append(.read)
        guard !replies.isEmpty else { throw DDCError.transport(-1) }
        return try replies.removeFirst().get()
    }
}

final class DDCDeviceTests: XCTestCase {
    static let ok100: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10, 0x00, 0x00, 0x64, 0x00, 0x64, 0x00]

    private func makeDevice(_ t: FakeTransport) -> DDCDevice {
        DDCDevice(transport: t, sleep: { t.events.append(.sleep($0)) })
    }

    func testGetWritesRequestThenReadsReply() throws {
        let t = FakeTransport(replies: [.success(Self.ok100)])
        let v = try makeDevice(t).get(.brightness)
        XCTAssertEqual(v, ControlValue(current: 100, max: 100))
        XCTAssertTrue(t.events.contains(.write(DDCProtocol.getRequest(0x10))))
    }

    func testGetRetriesUpToFourTimesOnTransportError() throws {
        let fail = Result<[UInt8], DDCError>.failure(.transport(-1))
        let t = FakeTransport(replies: [fail, fail, fail, .success(Self.ok100)])
        XCTAssertEqual(try makeDevice(t).get(.brightness).current, 100)

        let t2 = FakeTransport(replies: [fail, fail, fail, fail])
        XCTAssertThrowsError(try makeDevice(t2).get(.brightness)) {
            XCTAssertEqual($0 as? DDCError, .unresponsive)
        }
        XCTAssertEqual(t2.events.filter { $0 == .read }.count, 4)
    }

    func testSetWritesSetRequestAndWaits() throws {
        let t = FakeTransport(replies: [])
        try makeDevice(t).set(.brightness, 95)
        guard let w = t.events.firstIndex(of: .write(DDCProtocol.setRequest(0x10, value: 95))) else {
            return XCTFail("set request was not written")
        }
        guard case .sleep(let us)? = t.events.dropFirst(w + 1).first else {
            return XCTFail("no sleep after set write")
        }
        XCTAssertGreaterThanOrEqual(us, 50_000)
    }

    func testGetWaitsBetweenWriteAndRead() throws {
        let t = FakeTransport(replies: [.success(Self.ok100)])
        _ = try makeDevice(t).get(.brightness)
        let w = try XCTUnwrap(t.events.firstIndex(of: .write(DDCProtocol.getRequest(0x10))))
        let r = try XCTUnwrap(t.events.firstIndex(of: .read))
        let waited = t.events[w..<r].reduce(UInt32(0)) { acc, e in
            if case .sleep(let us) = e { return acc + us } else { return acc }
        }
        XCTAssertGreaterThanOrEqual(waited, 50_000)
    }

    func testUnsupportedReplyIsNotRetried() {
        let unsupported: [UInt8] = [0x6E, 0x88, 0x02, 0x01, 0x10, 0, 0, 0, 0, 0, 0]
        let t = FakeTransport(replies: [.success(unsupported), .success(Self.ok100)])
        XCTAssertThrowsError(try makeDevice(t).get(.brightness)) {
            XCTAssertEqual($0 as? DDCError, .unsupported)
        }
        XCTAssertEqual(t.events.filter { $0 == .read }.count, 1)
    }
}
