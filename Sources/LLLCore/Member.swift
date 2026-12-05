import Foundation

public struct Member: Equatable, Sendable, Decodable {
    public var id: String
    public var name: String
    public var email: String
    public var kind: String
    public var owner: String

    public init(id: String, name: String, email: String, kind: String, owner: String) {
        self.id = id
        self.name = name
        self.email = email
        self.kind = kind
        self.owner = owner
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        name = c.str(.name)
        email = c.str(.email)
        kind = c.str(.kind)
        owner = c.str(.owner)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, email, kind, owner
    }
}
