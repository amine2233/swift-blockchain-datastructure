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

    @Test("a single-element tree's root node is a leaf with no children")
    func singleElementRootNodeIsALeaf() throws {
        let tree = try MerkleTree(elements: ["only"])

        #expect(tree.rootNode.isLeaf)
        #expect(tree.rootNode.children == nil)
        #expect(tree.rootNode.leafIndex == 0)
        #expect(tree.rootNode.hash == tree.root)
    }

    @Test("the root node's hash matches the flat root, and leaves cover every element in order")
    func rootNodeMatchesFlatRootAndLeafOrder() throws {
        let elements = ["a", "b", "c", "d", "e"]
        let tree = try MerkleTree(elements: elements)

        #expect(tree.rootNode.hash == tree.root)
        #expect(tree.rootNode.leafRange == 0 ..< elements.count)

        var collectedLeaves: [MerkleTree<String>.MerkleNode] = []
        func collectLeaves(_ node: MerkleTree<String>.MerkleNode) {
            guard let children = node.children else {
                collectedLeaves.append(node)
                return
            }

            for child in children {
                collectLeaves(child)
            }
        }
        collectLeaves(tree.rootNode)

        #expect(collectedLeaves.map(\.hash) == tree.leafHashes)
        #expect(collectedLeaves.map(\.leafIndex) == elements.indices.map { $0 })
    }

    @Test("every internal node has exactly two children, and every node has a unique id")
    func everyInternalNodeHasTwoChildren() throws {
        let tree = try MerkleTree(elements: ["a", "b", "c", "d", "e", "f", "g"])

        var allNodes: [MerkleTree<String>.MerkleNode] = []
        func visit(_ node: MerkleTree<String>.MerkleNode) {
            allNodes.append(node)
            node.children?.forEach(visit)
        }
        visit(tree.rootNode)

        for node in allNodes where !node.isLeaf {
            #expect(node.children?.count == 2)
        }

        let ids = Set(allNodes.map(\.id))
        #expect(ids.count == allNodes.count)
    }

    @Test("MerkleNode is Hashable, so equal nodes dedupe in a Set")
    func nodeIsHashable() throws {
        let tree = try MerkleTree(elements: ["a", "b"])
        let nodeSet: Set<MerkleTree<String>.MerkleNode> = [tree.rootNode, tree.rootNode]

        #expect(nodeSet.count == 1)
    }

    @Test("iterates leaf nodes in element order via Sequence/Collection conformance")
    func iteratesLeavesInOrder() throws {
        let elements = ["a", "b", "c", "d", "e"]
        let tree = try MerkleTree(elements: elements)

        #expect(tree.count == elements.count)
        #expect(Array(tree).map(\.hash) == tree.leafHashes)
        #expect(tree.map(\.leafIndex) == elements.indices.map { $0 })
        #expect(tree.first?.hash == tree.leafHashes.first)
        #expect(tree.last?.hash == tree.leafHashes.last)
        #expect(tree.allSatisfy { $0.isLeaf })
    }

    @Test("supports indexed access and slicing like an Array")
    func supportsIndexedAccessAndSlicing() throws {
        let tree = try MerkleTree(elements: ["a", "b", "c", "d"])

        #expect(tree[0].hash == tree.leafHashes[0])
        #expect(tree[tree.index(before: tree.endIndex)].hash == tree.leafHashes.last)
        #expect(tree.prefix(2).map(\.hash) == Array(tree.leafHashes.prefix(2)))
    }
}
