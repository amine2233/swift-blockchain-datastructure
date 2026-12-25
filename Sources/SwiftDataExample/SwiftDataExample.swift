import BlockchainDataStructure
import Foundation
import SwiftData

/// A minimal payload used by this example.
///
/// `BlockchainDataStructure` itself is payload-agnostic — this type only exists to give the
/// persistence example something concrete to store.
struct Transaction: Codable, Sendable, Hashable {
    let sender: String
    let recipient: String
    let amount: Double
}

/// Shows how a host app can back a ``Blockchain`` with SwiftData instead of flat JSON.
///
/// This example only builds on Apple platforms, since SwiftData is unavailable on Linux; see
/// `Examples` for a cross-platform JSON persistence example that also runs under Vapor/Linux.
///
/// Each ``Block`` is mirrored into a `StoredBlock` model; the payload itself is kept as encoded
/// `Data` so `StoredBlock` does not need to be generic (SwiftData models cannot be generic).
@Model
final class StoredBlock {
    var index: Int
    var timestamp: Date
    var payloadData: Data
    var previousHash: String
    var blockHash: String

    init(index: Int, timestamp: Date, payloadData: Data, previousHash: String, blockHash: String) {
        self.index = index
        self.timestamp = timestamp
        self.payloadData = payloadData
        self.previousHash = previousHash
        self.blockHash = blockHash
    }
}

enum SwiftDataExample {
    static func run() async throws {
        let container = try ModelContainer(
            for: StoredBlock.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)

        var chain = try Blockchain(
            genesisPayload: Transaction(sender: "network", recipient: "alice", amount: 50)
        )
        try chain.append(Transaction(sender: "alice", recipient: "bob", amount: 10))

        try save(chain, in: context)
        let restored: Blockchain<Transaction> = try load(from: context)

        try restored.validate()
        print("Restored \(restored.count) blocks from SwiftData; chain is valid.")
    }

    static func save(_ chain: Blockchain<Transaction>, in context: ModelContext) throws {
        for block in chain {
            let payloadData = try JSONEncoder().encode(block.payload)
            context.insert(
                StoredBlock(
                    index: block.index,
                    timestamp: block.timestamp,
                    payloadData: payloadData,
                    previousHash: block.previousHash,
                    blockHash: block.hash
                )
            )
        }
        try context.save()
    }

    static func load<Payload: Codable & Sendable & Hashable>(
        from context: ModelContext
    ) throws -> Blockchain<Payload> {
        let descriptor = FetchDescriptor<StoredBlock>()
        let storedBlocks = try context.fetch(descriptor).sorted { $0.index < $1.index }

        let decoder = JSONDecoder()
        let blocks: [Block<Payload>] = try storedBlocks.map { stored in
            let payload = try decoder.decode(Payload.self, from: stored.payloadData)
            let patch = StoredBlockPatch(
                index: stored.index,
                timestamp: stored.timestamp,
                payload: payload,
                previousHash: stored.previousHash,
                hash: stored.blockHash
            )
            let data = try JSONEncoder().encode(patch)
            return try decoder.decode(Block<Payload>.self, from: data)
        }

        return try Blockchain(blocks: blocks)
    }
}

/// Mirrors ``Block``'s coding keys so a `Block` can be decoded from values read back from
/// `StoredBlock`, without needing a non-hashing initializer on `Block` itself.
private struct StoredBlockPatch<Payload: Codable & Sendable & Hashable>: Codable {
    let index: Int
    let timestamp: Date
    let payload: Payload
    let previousHash: String
    let hash: String
}
