/// Errors produced while building or validating a ``Blockchain`` or ``MerkleTree``.
public enum BlockchainError: Error, Sendable, Equatable {
    /// A chain was built from an empty block array.
    case emptyChain
    /// The first block of the chain is not a valid genesis block.
    case invalidGenesisBlock
    /// A block's recomputed hash does not match its stored ``Block/hash``.
    case hashMismatch(index: Int)
    /// A block's ``Block/previousHash`` does not match the hash of the block before it.
    case brokenPreviousHashLink(index: Int)
    /// A ``MerkleTree`` was built from an empty element array.
    case emptyMerkleTree
    /// A ``MerkleTree`` proof or lookup was requested for an index outside the leaves' bounds.
    case merkleIndexOutOfRange(index: Int)
}

extension BlockchainError: CustomStringConvertible {
    public var description: String {
        switch self {
        case .emptyChain:
            "The chain has no blocks."
        case .invalidGenesisBlock:
            "The first block is not a valid genesis block."
        case let .hashMismatch(index):
            "Block \(index)'s stored hash does not match its recomputed hash."
        case let .brokenPreviousHashLink(index):
            "Block \(index)'s previousHash does not match the hash of the block before it."
        case .emptyMerkleTree:
            "The Merkle tree has no elements."
        case let .merkleIndexOutOfRange(index):
            "Merkle tree leaf index \(index) is out of range."
        }
    }
}
