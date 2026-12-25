import BlockchainDataStructure
import Foundation

/// Shows how a host app can save a ``Blockchain`` to disk and restore it, entirely outside of
/// the `BlockchainDataStructure` library: the package only models the data structure, so
/// persistence is the caller's responsibility.
enum JSONPersistenceExample {
    static func run() async throws {
        var chain = try Blockchain(
            genesisPayload: Transaction(sender: "network", recipient: "alice", amount: 50)
        )
        try chain.append(Transaction(sender: "alice", recipient: "bob", amount: 10))
        try chain.append(Transaction(sender: "bob", recipient: "carol", amount: 5))

        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("blockchain.json")

        try save(chain, to: fileURL)
        let restored = try load(from: fileURL)

        try restored.validate()
        print("Restored \(restored.count) blocks from \(fileURL.path); chain is valid.")
    }

    static func save(_ chain: Blockchain<Transaction>, to url: URL) throws {
        let data = try JSONEncoder().encode(chain.blocks)
        try data.write(to: url, options: .atomic)
    }

    static func load(from url: URL) throws -> Blockchain<Transaction> {
        let data = try Data(contentsOf: url)
        let blocks = try JSONDecoder().decode([Block<Transaction>].self, from: data)
        return try Blockchain(blocks: blocks)
    }
}
