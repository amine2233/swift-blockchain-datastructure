# swift-blockchain-datastructure

A hash-linked blockchain data structure for Swift. `Block` and `Blockchain` are plain,
`Codable`/`Sendable`/`Hashable` value types with no persistence or networking opinions, so they
drop into any Swift project — including server-side frameworks such as Vapor on Linux.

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

See `Sources/Examples` for a cross-platform JSON persistence example, and
`Sources/SwiftDataExample` (Apple platforms only) for a SwiftData-backed example.

## Development

```
swift build
swift test
```

`mise.toml` defines helper tasks: `mise run format`, `mise run test`, `mise run release --dry-run`.
