import Foundation

/// Converts raw bytes (such as a SHA-256 digest) to a lowercase hexadecimal string, without
/// relying on `String(format:)`, which is a known Linux Foundation portability gotcha.
enum HexEncoding {
    private static let digits = Array("0123456789abcdef")

    static func string<Bytes: Sequence>(from bytes: Bytes) -> String where Bytes.Element == UInt8 {
        var characters: [Character] = []
        characters.reserveCapacity(bytes.underestimatedCount * 2)
        for byte in bytes {
            characters.append(digits[Int(byte >> 4)])
            characters.append(digits[Int(byte & 0x0F)])
        }
        return String(characters)
    }
}
