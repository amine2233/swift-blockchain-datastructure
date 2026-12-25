/// A hash-linked chain of ``Block`` values.
///
/// `Blockchain` is the data structure only: it builds a genesis block, appends new blocks
/// linked to the previous one, and validates the integrity of the chain. It does not persist
/// itself anywhere — see the package's examples for how a host app can save and restore a
/// chain (for instance to JSON or to SwiftData).
///
/// `Blockchain` is a value type and conforms to `RandomAccessCollection`, so it can be iterated,
/// indexed, and used with the standard sequence/collection algorithms just like an `Array`:
///
/// ```swift
/// var chain = try Blockchain(genesisPayload: "genesis")
/// try chain.append("first")
///
/// for block in chain {
///     print(block.index, block.hash)
/// }
///
/// let latest = chain.last
/// let firstTwo = chain.prefix(2)
/// ```
public struct Blockchain<Payload: Codable & Sendable & Hashable>: Sendable {
    private var storage: [Block<Payload>]

    /// Creates a new chain with a single genesis block holding `genesisPayload`.
    public init(genesisPayload: Payload) throws {
        let genesis = try Block<Payload>(
            index: 0,
            payload: genesisPayload,
            previousHash: Block<Payload>.genesisPreviousHash
        )
        self.storage = [genesis]
    }

    /// Reconstructs a chain from previously produced blocks, validating them in the process.
    public init(blocks: [Block<Payload>]) throws {
        try Self.validate(blocks, startingAt: 0)
        self.storage = blocks
    }

    public var blocks: [Block<Payload>] {
        storage
    }

    public var latestBlock: Block<Payload> {
        storage[storage.count - 1]
    }

    /// Builds a new block for `payload`, links it to ``latestBlock``, and appends it.
    @discardableResult
    public mutating func append(_ payload: Payload) throws -> Block<Payload> {
        let previous = latestBlock
        let newBlock = try Block<Payload>(
            index: previous.index + 1,
            payload: payload,
            previousHash: previous.hash
        )
        storage.append(newBlock)
        return newBlock
    }

    /// Throws if the chain's genesis block, hashes, or links are invalid.
    ///
    /// This re-checks every block from the genesis block onward. When a prefix of the chain is
    /// already known to be valid (for instance because it was validated by an earlier call and
    /// hasn't changed since), ``validate(since:)`` can skip re-checking that prefix.
    public func validate() throws {
        try Self.validate(storage, startingAt: 0)
    }

    /// Throws if block `index` and everything after it are invalid, without re-checking the
    /// blocks before `index`.
    ///
    /// Use this after appending to a chain whose prefix up to (and including) `index - 1` is
    /// already known to be valid: it avoids re-hashing and re-encoding every earlier block,
    /// which matters for a long-running process that keeps appending to the same chain.
    /// `index` must still be linked correctly to block `index - 1`, which this checks.
    public func validate(since index: Int) throws {
        try Self.validate(storage, startingAt: index)
    }

    public var isValid: Bool {
        (try? validate()) != nil
    }

    /// The block whose ``Block/hash`` equals `hash`, if any.
    public func block(withHash hash: String) -> Block<Payload>? {
        storage.first { $0.hash == hash }
    }

    /// Whether any block's ``Block/hash`` equals `hash`.
    public func contains(hash: String) -> Bool {
        storage.contains { $0.hash == hash }
    }

    private static func validate(_ blocks: [Block<Payload>], startingAt start: Int) throws {
        guard let first = blocks.first else {
            throw BlockchainError.emptyChain
        }
        guard first.index == 0, first.previousHash == Block<Payload>.genesisPreviousHash else {
            throw BlockchainError.invalidGenesisBlock
        }
        guard blocks.indices.contains(start) || start == blocks.endIndex else {
            throw BlockchainError.hashMismatch(index: start)
        }

        let startPosition = Swift.max(start, blocks.startIndex)
        for position in blocks.indices where position >= startPosition {
            let block = blocks[position]
            let expectedHash = try BlockHasher.hash(
                index: block.index,
                timestamp: block.timestamp,
                payload: block.payload,
                previousHash: block.previousHash
            )
            guard expectedHash == block.hash else {
                throw BlockchainError.hashMismatch(index: block.index)
            }
            guard position > 0 else { continue }

            let previous = blocks[position - 1]
            guard block.previousHash == previous.hash, block.index == previous.index + 1 else {
                throw BlockchainError.brokenPreviousHashLink(index: block.index)
            }
        }
    }
}

extension Blockchain: Equatable {}

extension Blockchain: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(storage)
    }
}

extension Blockchain: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let blocks = try container.decode([Block<Payload>].self)
        try self.init(blocks: blocks)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storage)
    }
}

extension Blockchain: CustomStringConvertible {
    public var description: String {
        "Blockchain(\(storage.count) blocks, latest hash: \(latestBlock.hash))"
    }
}

extension Blockchain: RandomAccessCollection {
    public var startIndex: Int {
        storage.startIndex
    }

    public var endIndex: Int {
        storage.endIndex
    }

    public subscript(position: Int) -> Block<Payload> {
        storage[position]
    }

    public func index(after position: Int) -> Int {
        storage.index(after: position)
    }

    public func index(before position: Int) -> Int {
        storage.index(before: position)
    }
}
