import XCTest
@testable import DisplayKit

final class DDCProtocolTests: XCTestCase {
    func testGetRequestForBrightness() {
        XCTAssertEqual(DDCProtocol.getRequest(0x10), [0x82, 0x01, 0x10, 0xAC])
    }

    func testSetRequestForBrightness95() {
        XCTAssertEqual(DDCProtocol.setRequest(0x10, value: 95), [0x84, 0x03, 0x10, 0x00, 0x5F, 0xF7])
    }

    func testParseValidReply() throws {
        let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10, 0x00, 0x00, 0x64, 0x00, 0x64, 0x00]
        XCTAssertEqual(try DDCProtocol.parseGetReply(reply, expecting: 0x10), ControlValue(current: 100, max: 100))
    }

    func testParseUnsupportedReply() {
        let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x01, 0x10, 0, 0, 0, 0, 0, 0]
        XCTAssertThrowsError(try DDCProtocol.parseGetReply(reply, expecting: 0x10)) {
            XCTAssertEqual($0 as? DDCError, .unsupported)
        }
    }

    func testParseMalformedReplies() {
        let wrongCode: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x12, 0, 0, 0x64, 0, 0x64, 0]
        let wrongOpcode: [UInt8] = [0x6E, 0x88, 0x03, 0x00, 0x10, 0, 0, 0x64, 0, 0x64, 0]
        let tooShort: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10]
        for reply in [wrongCode, wrongOpcode, tooShort] {
            XCTAssertThrowsError(try DDCProtocol.parseGetReply(reply, expecting: 0x10)) {
                XCTAssertEqual($0 as? DDCError, .malformed)
            }
        }
    }

    func testParseRejectsZeroMaxAsMalformed() {                 // Important 7
        let reply: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10, 0x00, 0x00, 0x00, 0x00, 0x32, 0x00]
        XCTAssertThrowsError(try DDCProtocol.parseGetReply(reply, expecting: 0x10)) {
            XCTAssertEqual($0 as? DDCError, .malformed)
        }
    }
}
