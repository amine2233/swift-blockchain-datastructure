import Crypto
import Foundation

/// A Merkle tree over a list of `Element` values, letting a ``Block`` payload commit to many
/// items (such as transactions) through a single root hash, with proofs that an item is part of
/// that commitment without needing the whole list.
///
/// Leaf and internal node hashes use distinct domain-separation prefixes (as in
/// [RFC 6962](https://www.rfc-editor.org/rfc/rfc6962)), so a leaf hash can never be mistaken for
/// an internal node hash. An odd node at any level is carried up unchanged rather than duplicated,
/// which avoids the duplicate-leaf forgery described in
/// [CVE-2012-2459](https://nvd.nist.gov/vuln/detail/CVE-2012-2459).
///
/// `MerkleTree` is a value type and conforms to `RandomAccessCollection`, iterating its leaf
/// ``MerkleNode``s in the order the elements were supplied — so it can be iterated, indexed, and
/// used with the standard sequence/collection algorithms, or dropped straight into SwiftUI's
/// `ForEach`:
///
/// ```swift
/// let tree = try MerkleTree(elements: transactions)
/// for leaf in tree {
///     print(leaf.hash)
/// }
/// ```
public struct MerkleTree<Element: Codable & Sendable & Hashable>: Sendable {
    private static var leafPrefix: UInt8 {
        0x00
    }

    private static var nodePrefix: UInt8 {
        0x01
    }

    private let leafNodes: [MerkleNode]

    /// The hex-encoded hash of every leaf, in the order the elements were supplied.
    public let leafHashes: [String]

    /// The hex-encoded root hash committing to every leaf.
    public let root: String

    /// The tree's full shape, from the root down to each leaf.
    ///
    /// `MerkleNode.children` is `nil` for a leaf and a non-`nil` array for every internal node,
    /// matching the contract SwiftUI's `List(_:children:)` and `OutlineGroup` expect to decide
    /// which rows can be disclosed:
    ///
    /// ```swift
    /// List(tree.rootNode, children: \.children) { node in
    ///     Text(node.hash)
    /// }
    /// ```
    public let rootNode: MerkleNode

    /// Builds a tree over `elements`. Throws if any element fails to encode.
    public init(elements: [Element]) throws {
        guard !elements.isEmpty else {
            throw BlockchainError.emptyMerkleTree
        }

        let leafNodes = try elements.enumerated().map { index, element in
            try MerkleNode(
                hash: Self.leafHash(of: element),
                leafRange: index ..< (index + 1),
                children: nil
            )
        }

        self.leafNodes = leafNodes
        self.leafHashes = leafNodes.map(\.hash)
        self.rootNode = Self.combine(leafNodes)
        self.root = rootNode.hash
    }

    /// Builds an inclusion proof for the element at `index`. Throws if `index` is out of range.
    public func proof(forLeafAt index: Int) throws -> MerkleProof {
        guard leafHashes.indices.contains(index) else {
            throw BlockchainError.merkleIndexOutOfRange(index: index)
        }

        var siblings: [Sibling] = []
        var levelHashes = leafHashes
        var position = index

        while levelHashes.count > 1 {
            let isRightNode = position % 2 == 1
            let siblingIndex = isRightNode ? position - 1 : position + 1
            if levelHashes.indices.contains(siblingIndex) {
                let side: Side = isRightNode ? .left : .right
                siblings.append(Sibling(hash: levelHashes[siblingIndex], side: side))
            }
            levelHashes = Self.nextLevel(from: levelHashes)
            position /= 2
        }

        return MerkleProof(leafHash: leafHashes[index], siblings: siblings)
    }

    private static func leafHash(of element: Element) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(element)
        var digestInput = Data([leafPrefix])
        digestInput.append(data)
        return HexEncoding.string(from: SHA256.hash(data: digestInput))
    }

    private static func nodeHash(left: String, right: String) -> String {
        var digestInput = Data([nodePrefix])
        digestInput.append(contentsOf: Array(left.utf8))
        digestInput.append(contentsOf: Array(right.utf8))
        return HexEncoding.string(from: SHA256.hash(data: digestInput))
    }

    private static func nextLevel(from hashes: [String]) -> [String] {
        var result: [String] = []
        result.reserveCapacity((hashes.count + 1) / 2)
        var index = 0
        while index < hashes.count {
            if index + 1 < hashes.count {
                result.append(nodeHash(left: hashes[index], right: hashes[index + 1]))
            } else {
                result.append(hashes[index])
            }
            index += 2
        }
        return result
    }

    /// Folds `nodes` up to a single root, pairing adjacent nodes at every level and carrying an
    /// odd node forward unchanged (never duplicated) until it finds a partner. Produces the same
    /// hashes as ``nextLevel(from:)``, but keeps every intermediate node for ``rootNode``.
    private static func combine(_ nodes: [MerkleNode]) -> MerkleNode {
        var level = nodes
        while level.count > 1 {
            var nextLevel: [MerkleNode] = []
            nextLevel.reserveCapacity((level.count + 1) / 2)
            var index = 0
            while index < level.count {
                if index + 1 < level.count {
                    let left = level[index]
                    let right = level[index + 1]
                    nextLevel.append(
                        MerkleNode(
                            hash: nodeHash(left: left.hash, right: right.hash),
                            leafRange: left.leafRange.lowerBound ..< right.leafRange.upperBound,
                            children: [left, right]
                        )
                    )
                } else {
                    nextLevel.append(level[index])
                }
                index += 2
            }
            level = nextLevel
        }
        return level[0]
    }
}

extension MerkleTree: RandomAccessCollection {
    public var startIndex: Int {
        leafNodes.startIndex
    }

    public var endIndex: Int {
        leafNodes.endIndex
    }

    public subscript(position: Int) -> MerkleNode {
        leafNodes[position]
    }

    public func index(after position: Int) -> Int {
        leafNodes.index(after: position)
    }

    public func index(before position: Int) -> Int {
        leafNodes.index(before: position)
    }
}

extension MerkleTree {
    /// One node of a ``MerkleTree``'s shape, from the root down to each leaf.
    ///
    /// `children` is `nil` for a leaf and a 2-element array for every internal node (an odd node
    /// carried up unchanged is never re-wrapped, so every node with children has exactly two).
    /// `id` is the range of leaf positions the node spans, which is unique for every node in a
    /// given tree.
    public struct MerkleNode: Sendable, Equatable, Hashable {
        /// The node's hex-encoded hash: a leaf hash, or the hash of its two children.
        public let hash: String

        /// The span of leaf positions this node covers, used as ``id``.
        public let leafRange: Range<Int>

        /// `nil` for a leaf; the node's two children otherwise.
        public let children: [MerkleNode]?

        /// Whether this node is a leaf (has no children).
        public var isLeaf: Bool {
            children == nil
        }

        /// The element's position among the tree's leaves, or `nil` for an internal node.
        public var leafIndex: Int? {
            isLeaf ? leafRange.lowerBound : nil
        }
    }

    /// Proves that a leaf hash is included in a ``MerkleTree``'s root, without needing the full
    /// list of elements.
    public struct MerkleProof: Sendable, Equatable {
        public let leafHash: String
        public let siblings: [Sibling]

        /// Recomputes the root from ``leafHash`` and ``siblings`` and compares it to `root`.
        public func verify(against root: String) -> Bool {
            var current = leafHash
            for sibling in siblings {
                switch sibling.side {
                case .left:
                    current = MerkleTree.nodeHash(left: sibling.hash, right: current)
                case .right:
                    current = MerkleTree.nodeHash(left: current, right: sibling.hash)
                }
            }
            return current == root
        }
    }

    /// One sibling hash encountered while climbing from a leaf to the root.
    public struct Sibling: Sendable, Equatable {
        public let hash: String
        public let side: Side
    }

    /// Which side of a node a ``Sibling`` sits on while climbing to the root.
    public enum Side: Sendable, Equatable {
        case left
        case right
    }
}

extension MerkleTree.MerkleNode: Identifiable {
    /// The range of leaf positions a node spans is unique within its tree, so it doubles as a
    /// stable identity for SwiftUI's `List(_:children:)` and `OutlineGroup`.
    public var id: Range<Int> {
        leafRange
    }
}
