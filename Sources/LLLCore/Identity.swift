import Foundation

public struct Identity: Equatable, Sendable, Decodable {
    public var id: String
    public var name: String
    public var kind: String
    public var server: String
    public var team: String

    public init(id: String, name: String, kind: String, server: String, team: String) {
        self.id = id
        self.name = name
        self.kind = kind
        self.server = server
        self.team = team
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        name = c.str(.name)
        kind = c.str(.kind)
        server = c.str(.server)
        team = c.str(.team)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, kind, server, team
    }
}
