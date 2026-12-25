import Foundation

/// A single, immutable element of a ``Blockchain``.
///
/// A block carries an arbitrary `Payload` and is cryptographically linked to the block before
/// it through ``previousHash``. Its own ``hash`` is derived from its content, so any change to
/// the block invalidates it.
public struct Block<Payload: Codable & Sendable & Hashable>: Codable, Sendable, Hashable {
    /// The `previousHash` used by the first block of a chain.
    public static var genesisPreviousHash: String {
        "0"
    }

    public let index: Int
    public let timestamp: Date
    public let payload: Payload
    public let previousHash: String
    public let hash: String

    /// Creates a block and computes its ``hash`` from its content.
    public init(
        index: Int,
        timestamp: Date = Date(),
        payload: Payload,
        previousHash: String
    ) throws {
        self.index = index
        self.timestamp = timestamp
        self.payload = payload
        self.previousHash = previousHash
        self.hash = try BlockHasher.hash(
            index: index,
            timestamp: timestamp,
            payload: payload,
            previousHash: previousHash
        )
    }
}

extension Block: CustomStringConvertible {
    public var description: String {
        "Block(index: \(index), hash: \(hash), previousHash: \(previousHash))"
    }
}

extension Block: Identifiable {
    /// A block's ``hash`` is unique within a valid ``Blockchain``, so it doubles as a stable
    /// identity for SwiftUI's `List`/`ForEach(_:)`, which need one without an explicit `id:`.
    public var id: String {
        hash
    }
}
