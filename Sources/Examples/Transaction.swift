/// A minimal payload used by the examples in this target.
///
/// `BlockchainDataStructure` itself is payload-agnostic — this type only exists to give the
/// persistence examples something concrete to store.
struct Transaction: Codable, Sendable, Hashable {
    let sender: String
    let recipient: String
    let amount: Double
}
