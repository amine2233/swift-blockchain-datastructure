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
public struct MerkleTree<Element: Codable & Sendable & Hashable>: Sendable {
    private static var leafPrefix: UInt8 {
        0x00
    }

    private static var nodePrefix: UInt8 {
        0x01
    }

    /// The hex-encoded hash of every leaf, in the order the elements were supplied.
    public let leafHashes: [String]

    /// The hex-encoded root hash committing to every leaf.
    public let root: String

    /// Builds a tree over `elements`. Throws if any element fails to encode.
    public init(elements: [Element]) throws {
        guard !elements.isEmpty else {
            throw BlockchainError.emptyMerkleTree
        }

        self.leafHashes = try elements.map(Self.leafHash(of:))
        self.root = Self.computeRoot(from: leafHashes)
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

    private static func computeRoot(from leafHashes: [String]) -> String {
        var level = leafHashes
        while level.count > 1 {
            level = nextLevel(from: level)
        }
        return level[0]
    }
}

extension MerkleTree {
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
