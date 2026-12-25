import Foundation
import Testing
@testable import BlockchainDataStructure

@Suite("MerkleTree")
struct MerkleTreeTests {
    @Test("rejects an empty element list")
    func rejectsEmptyElements() {
        #expect(throws: BlockchainError.emptyMerkleTree) {
            try MerkleTree<String>(elements: [])
        }
    }

    @Test("a single element's root is derived from its own leaf hash, not the element itself")
    func singleElementRootIsDomainSeparated() throws {
        let tree = try MerkleTree(elements: ["only"])

        #expect(tree.leafHashes.count == 1)
        #expect(tree.root == tree.leafHashes[0])
    }

    @Test("produces a deterministic root for the same elements")
    func deterministicRoot() throws {
        let first = try MerkleTree(elements: ["a", "b", "c", "d"])
        let second = try MerkleTree(elements: ["a", "b", "c", "d"])

        #expect(first.root == second.root)
    }

    @Test("changing any element changes the root")
    func tamperedElementChangesRoot() throws {
        let original = try MerkleTree(elements: ["a", "b", "c", "d"])
        let tampered = try MerkleTree(elements: ["a", "b", "c", "tampered"])

        #expect(original.root != tampered.root)
    }

    @Test("reordering elements changes the root")
    func reorderingChangesRoot() throws {
        let original = try MerkleTree(elements: ["a", "b", "c", "d"])
        let reordered = try MerkleTree(elements: ["b", "a", "c", "d"])

        #expect(original.root != reordered.root)
    }

    @Test("an odd number of leaves still produces a stable root (carried up, not duplicated)")
    func oddLeafCountIsStable() throws {
        let tree = try MerkleTree(elements: ["a", "b", "c"])
        let sameTree = try MerkleTree(elements: ["a", "b", "c"])

        #expect(tree.root == sameTree.root)
        #expect(tree.leafHashes.count == 3)
    }

    @Test(
        "every leaf produces a proof that verifies against the root",
        arguments: [
            ["a"],
            ["a", "b"],
            ["a", "b", "c"],
            ["a", "b", "c", "d"],
            ["a", "b", "c", "d", "e"]
        ]
    )
    func everyLeafHasAVerifyingProof(elements: [String]) throws {
        let tree = try MerkleTree(elements: elements)

        for index in elements.indices {
            let proof = try tree.proof(forLeafAt: index)
            #expect(proof.verify(against: tree.root))
        }
    }

    @Test("a proof does not verify against a different root")
    func proofFailsAgainstWrongRoot() throws {
        let tree = try MerkleTree(elements: ["a", "b", "c", "d"])
        let otherTree = try MerkleTree(elements: ["w", "x", "y", "z"])

        let proof = try tree.proof(forLeafAt: 0)
        #expect(!proof.verify(against: otherTree.root))
    }

    @Test("a proof with a tampered leaf hash does not verify")
    func proofFailsWithTamperedLeafHash() throws {
        let tree = try MerkleTree(elements: ["a", "b", "c", "d"])
        var proof = try tree.proof(forLeafAt: 0)
        proof = MerkleTree<String>.MerkleProof(
            leafHash: "not-the-real-leaf-hash", siblings: proof.siblings
        )

        #expect(!proof.verify(against: tree.root))
    }

    @Test("rejects a proof request for an out-of-range index")
    func rejectsOutOfRangeProofIndex() throws {
        let tree = try MerkleTree(elements: ["a", "b", "c"])

        #expect(throws: BlockchainError.merkleIndexOutOfRange(index: 3)) {
            try tree.proof(forLeafAt: 3)
        }
    }
}
