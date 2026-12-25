/// Errors produced while building or validating a ``Blockchain``.
public enum BlockchainError: Error, Sendable, Equatable {
    /// A chain was built from an empty block array.
    case emptyChain
    /// The first block of the chain is not a valid genesis block.
    case invalidGenesisBlock
    /// A block's recomputed hash does not match its stored ``Block/hash``.
    case hashMismatch(index: Int)
    /// A block's ``Block/previousHash`` does not match the hash of the block before it.
    case brokenPreviousHashLink(index: Int)
}
