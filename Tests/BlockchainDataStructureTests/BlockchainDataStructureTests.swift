import Foundation
import Testing
@testable import BlockchainDataStructure

private struct BlockPatch<Payload: Codable & Sendable & Hashable>: Codable {
    let index: Int
    let timestamp: Date
    let payload: Payload
    let previousHash: String
    let hash: String
}

private func tamperedCopy<Payload: Codable & Sendable & Hashable>(
    of block: Block<Payload>,
    payload: Payload
) throws -> Block<Payload> {
    let patch = BlockPatch(
        index: block.index,
        timestamp: block.timestamp,
        payload: payload,
        previousHash: block.previousHash,
        hash: block.hash
    )
    let data = try JSONEncoder().encode(patch)
    return try JSONDecoder().decode(Block<Payload>.self, from: data)
}

@Suite("Block")
struct BlockTests {
    @Test("computes a deterministic hash for the same content")
    func deterministicHash() throws {
        let timestamp = Date()
        let first = try Block(
            index: 0, timestamp: timestamp, payload: "genesis",
            previousHash: Block<String>.genesisPreviousHash
        )
        let second = try Block(
            index: 0, timestamp: timestamp, payload: "genesis",
            previousHash: Block<String>.genesisPreviousHash
        )

        #expect(first.hash == second.hash)
    }

    @Test("produces a different hash when the payload changes")
    func tamperedPayloadChangesHash() throws {
        let timestamp = Date()
        let original = try Block(
            index: 0, timestamp: timestamp, payload: "genesis",
            previousHash: Block<String>.genesisPreviousHash
        )
        let tampered = try Block(
            index: 0, timestamp: timestamp, payload: "tampered",
            previousHash: Block<String>.genesisPreviousHash
        )

        #expect(original.hash != tampered.hash)
    }

    @Test("uses its hash as its Identifiable id")
    func identifiableIdIsHash() throws {
        let block = try Block(
            index: 0, payload: "genesis", previousHash: Block<String>.genesisPreviousHash
        )

        #expect(block.id == block.hash)
    }
}

@Suite("Blockchain")
struct BlockchainTests {
    @Test("starts with a valid genesis block")
    func genesisBlock() throws {
        let chain = try Blockchain(genesisPayload: "genesis")

        #expect(chain.count == 1)
        #expect(chain[0].index == 0)
        #expect(chain[0].previousHash == Block<String>.genesisPreviousHash)
    }

    @Test("appends blocks linked to the previous hash")
    func appendLinksBlocks() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")
        try chain.append("second")

        #expect(chain.map(\.index) == [0, 1, 2])
        #expect(chain[1].previousHash == chain[0].hash)
        #expect(chain[2].previousHash == chain[1].hash)
    }

    @Test("validates an untampered chain")
    func validatesUntamperedChain() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")

        #expect(chain.isValid)
    }

    @Test("rejects a chain with a tampered block")
    func rejectsTamperedChain() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")
        var blocks = chain.blocks

        blocks[1] = try tamperedCopy(of: blocks[1], payload: "tampered")

        #expect(throws: BlockchainError.hashMismatch(index: 1)) {
            try Blockchain(blocks: blocks)
        }
    }

    @Test("rejects an empty chain")
    func rejectsEmptyChain() {
        #expect(throws: BlockchainError.emptyChain) {
            try Blockchain<String>(blocks: [])
        }
    }

    @Test("rejects a chain whose links are broken")
    func rejectsBrokenLink() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")
        try chain.append("second")
        var blocks = chain.blocks

        blocks.swapAt(1, 2)

        #expect(throws: BlockchainError.self) {
            try Blockchain(blocks: blocks)
        }
    }

    @Test("iterates blocks in order via Sequence/Collection conformance")
    func iteratesInOrder() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")
        try chain.append("second")

        var visitedIndexes: [Int] = []
        for block in chain {
            visitedIndexes.append(block.index)
        }

        #expect(visitedIndexes == [0, 1, 2])
        #expect(chain.first?.index == 0)
        #expect(chain.last?.index == 2)
        #expect(chain.count == 3)
        #expect(!chain.isEmpty)
        #expect(Array(chain.prefix(2)).map(\.index) == [0, 1])
    }

    @Test("round-trips through Codable")
    func codableRoundTrip() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")
        try chain.append("second")

        let data = try JSONEncoder().encode(chain)
        let decoded = try JSONDecoder().decode(Blockchain<String>.self, from: data)

        #expect(decoded == chain)
        #expect(decoded.map(\.payload) == ["genesis", "first", "second"])
    }

    @Test("rejects decoding a chain whose JSON has been tampered with")
    func codableRejectsTamperedJSON() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")
        var blocks = chain.blocks
        blocks[1] = try tamperedCopy(of: blocks[1], payload: "tampered")

        let data = try JSONEncoder().encode(blocks)

        #expect(throws: BlockchainError.hashMismatch(index: 1)) {
            try JSONDecoder().decode(Blockchain<String>.self, from: data)
        }
    }

    @Test("two chains with the same blocks are equal and hash equally")
    func equatableAndHashable() throws {
        let timestamp = Date()
        let genesis = try Block(
            index: 0, timestamp: timestamp, payload: "genesis",
            previousHash: Block<String>.genesisPreviousHash
        )
        let next = try Block(
            index: 1, timestamp: timestamp, payload: "first", previousHash: genesis.hash
        )

        let first = try Blockchain(blocks: [genesis, next])
        let second = try Blockchain(blocks: [genesis, next])

        #expect(first == second)
        #expect(first.hashValue == second.hashValue)

        var third = second
        try third.append("second")
        #expect(first != third)
    }

    @Test("looks up a block by its hash")
    func looksUpBlockByHash() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")

        let targetHash = chain[1].hash

        #expect(chain.block(withHash: targetHash)?.payload == "first")
        #expect(chain.contains(hash: targetHash))
        #expect(chain.block(withHash: "not-a-real-hash") == nil)
        #expect(!chain.contains(hash: "not-a-real-hash"))
    }

    @Test("validate(since:) accepts every valid suffix index, including the end index")
    func validateSinceAcceptsValidSuffixes() throws {
        var chain = try Blockchain(genesisPayload: "genesis")
        try chain.append("first")
        try chain.append("second")

        try chain.validate(since: 0)
        try chain.validate(since: 1)
        try chain.validate(since: 2)
        try chain.validate(since: chain.count)
    }

    @Test("validate(since:) rejects an out-of-range index")
    func validateSinceRejectsOutOfRangeIndex() throws {
        let chain = try Blockchain(genesisPayload: "genesis")

        #expect(throws: BlockchainError.self) {
            try chain.validate(since: chain.count + 1)
        }
    }
}
