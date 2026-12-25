import Crypto
import Foundation

/// Computes the deterministic hash used to link blocks together.
///
/// Hashing is provided by [swift-crypto](https://github.com/apple/swift-crypto), Apple's
/// cross-platform crypto package (CryptoKit on Apple platforms, BoringSSL on Linux), so this
/// module builds and behaves identically on Linux, which matters for server-side Swift
/// frameworks such as Vapor.
enum BlockHasher {
    private struct Input<Payload: Codable & Hashable>: Codable {
        let index: Int
        let timestamp: Date
        let payload: Payload
        let previousHash: String
    }

    private static let hexDigits = Array("0123456789abcdef")

    static func hash<Payload: Codable & Hashable>(
        index: Int,
        timestamp: Date,
        payload: Payload,
        previousHash: String
    ) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]

        let input = Input(
            index: index, timestamp: timestamp, payload: payload, previousHash: previousHash
        )
        let data = try encoder.encode(input)
        let digest = SHA256.hash(data: data)
        return digest.map(hexString(for:)).joined()
    }

    private static func hexString(for byte: UInt8) -> String {
        let high = hexDigits[Int(byte >> 4)]
        let low = hexDigits[Int(byte & 0x0F)]
        return String([high, low])
    }
}
