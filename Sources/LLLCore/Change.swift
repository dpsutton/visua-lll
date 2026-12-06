import Foundation

/// A single field change in a watch event: `{"from": …, "to": …}`.
/// A missing key or JSON null becomes `.null`.
public struct Change: Equatable, Sendable, Decodable, Encodable {
    public var from: JSONValue
    public var to: JSONValue

    public init(from: JSONValue, to: JSONValue) {
        self.from = from
        self.to = to
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(from, forKey: .from)
        try c.encode(to, forKey: .to)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        from = c.opt(.from) ?? .null
        to = c.opt(.to) ?? .null
    }

    private enum CodingKeys: String, CodingKey {
        case from, to
    }
}
