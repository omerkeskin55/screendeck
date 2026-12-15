import Foundation

public enum DDCError: Error, Equatable {
    case unsupported, malformed, transport(Int32), unresponsive
}

public enum VCP: UInt8 {
    case brightness = 0x10
    case contrast = 0x12
    case volume = 0x62
    case inputSource = 0x60
}

public enum DDCProtocol {
    /// Host adresi (0x6E) ile 0x51 ofsetinin XOR'u; her paketin sağlama toplamı buradan başlar.
    private static let checksumSeed: UInt8 = 0x6E ^ 0x51

    private static func withChecksum(_ body: [UInt8]) -> [UInt8] {
        body + [body.reduce(checksumSeed, ^)]
    }

    public static func getRequest(_ code: UInt8) -> [UInt8] {
        withChecksum([0x82, 0x01, code])
    }

    public static func setRequest(_ code: UInt8, value: Int) -> [UInt8] {
        let v = UInt16(clamping: value)
        return withChecksum([0x84, 0x03, code, UInt8(v >> 8), UInt8(v & 0xFF)])
    }

    /// Cevap düzeni: [2] opcode, [3] sonuç, [4] vcp, [6,7] max, [8,9] mevcut. Sağlama toplamı doğrulanmaz.
    public static func parseGetReply(_ reply: [UInt8], expecting code: UInt8) throws -> ControlValue {
        guard reply.count >= 10, reply[2] == 0x02 else { throw DDCError.malformed }
        if reply[3] == 0x01 { throw DDCError.unsupported }
        guard reply[3] == 0x00, reply[4] == code else { throw DDCError.malformed }
        let max = Int(reply[6]) << 8 | Int(reply[7])
        // max == 0 bozuk bir okumadır; kabul edilirse sonraki tüm yazmalar 0'a kısılır.
        guard max > 0 else { throw DDCError.malformed }
        return ControlValue(current: Int(reply[8]) << 8 | Int(reply[9]), max: max)
    }
}
