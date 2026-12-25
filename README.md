# swift-blockchain-datastructure

A hash-linked blockchain data structure for Swift. `Block`, `Blockchain` and `MerkleTree` are
plain, `Codable`/`Sendable`/`Hashable` value types with no persistence, networking or consensus
opinions, so they drop into any Swift project — including server-side frameworks such as Vapor
on Linux.

## Install

```swift
dependencies: [
    .package(url: "https://github.com/amine2233/swift-blockchain-datastructure.git", from: "1.0.0"),
],
```

Then add `BlockchainDataStructure` to your target's dependencies.

## Quick start

```swift
import BlockchainDataStructure

var chain = try Blockchain(genesisPayload: "genesis")
try chain.append("first")
try chain.append("second")

for block in chain {
    print(block.index, block.hash)
}

try chain.validate()
```

`Blockchain` conforms to `RandomAccessCollection`, so it supports iteration, indexing, and the
standard sequence/collection algorithms (`map`, `prefix`, `first`, `last`, …) just like `Array`.

## Features

- **`Block<Payload>`**: an immutable, `Codable`/`Sendable`/`Hashable` element carrying an
  arbitrary payload, self-hashed with SHA-256 ([swift-crypto](https://github.com/apple/swift-crypto),
  cross-platform including Linux) over its content and the previous block's hash.
- **`Blockchain<Payload>`**: a value type over `[Block<Payload>]`. Conforms to
  `RandomAccessCollection`, `Equatable`, `Hashable` and `Codable` (decoding re-validates the
  chain, so a `Blockchain` decoded from untrusted JSON is never silently corrupt).
  - `append(_:)` builds and links the next block.
  - `validate()` re-checks every block's hash and its link to the previous one.
  - `validate(since:)` re-checks only block `index` onward — use this after appending to a chain
    whose earlier blocks are already known-valid, to avoid re-hashing the whole history each time.
  - `block(withHash:)` / `contains(hash:)` look up a block by its hash.
- **`MerkleTree<Element>`**: an independent Merkle tree over a list of elements (such as
  transactions), with a `root` hash and per-leaf inclusion `proof(forLeafAt:)` /
  `MerkleProof.verify(against:)`. A `Block`'s payload can be a Merkle root to commit to many items
  without storing them all in the block itself. Leaf and internal node hashes are
  domain-separated ([RFC 6962](https://www.rfc-editor.org/rfc/rfc6962)-style), and an odd node at
  any level is carried up rather than duplicated, closing the forgery described in
  [CVE-2012-2459](https://nvd.nist.gov/vuln/detail/CVE-2012-2459). Conforms to
  `RandomAccessCollection` over its leaves, same as `Blockchain` does over its blocks.
- **`BlockchainError`**: the single error type for both `Blockchain` and `MerkleTree`, with a
  human-readable `description` for each case.

See `Sources/Examples` for a cross-platform JSON persistence example, and
`Sources/SwiftDataExample` (Apple platforms only) for a SwiftData-backed example.

## SwiftUI

`Block` conforms to `Identifiable` (its `id` is its `hash`), and `Blockchain` and `MerkleTree`
are both `RandomAccessCollection`s (of `Block` and of leaf `MerkleNode`, respectively), so either
drops straight into `List`/`ForEach` with no `id:` argument:

```swift
List(chain) { block in
    Text(block.description)
}
```

`MerkleTree.MerkleNode` also conforms to `Identifiable` (its `id` is the range of leaf positions
it spans) and exposes `children: [MerkleNode]?` — `nil` for a leaf, non-`nil` for every internal
node — matching the shape `List(_:children:)` and `OutlineGroup` expect for a disclosable tree:

```swift
List(tree.rootNode, children: \.children) { node in
    Text(node.hash)
}
```

Both types stay plain Swift (`Identifiable` is a standard library protocol), so
`BlockchainDataStructure` remains Linux/Vapor-compatible even though these conformances are
primarily there for SwiftUI.

## Concurrency

`Blockchain` and `Block` are plain value types, not actors: like `Array`, a single instance
mutated from multiple threads at once is a data race. In a server context (Vapor or otherwise)
where several requests share one chain, isolate the mutable chain behind your own `actor`, for
example:

```swift
actor BlockchainStore<Payload: Codable & Sendable & Hashable> {
    private var chain: Blockchain<Payload>

    init(genesisPayload: Payload) throws {
        chain = try Blockchain(genesisPayload: genesisPayload)
    }

    @discardableResult
    func append(_ payload: Payload) throws -> Block<Payload> {
        try chain.append(payload)
    }

    var blocks: [Block<Payload>] { chain.blocks }
}
```

Register one `BlockchainStore` per chain (not per request) in your app's services/DI container,
and every request goes through its actor-isolated `append`/read methods instead of touching a
shared `var chain` directly.

## Development

```
swift build
swift test
```

`mise.toml` defines helper tasks: `mise run format`, `mise run test`, `mise run release --dry-run`.
