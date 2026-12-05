import Foundation

public struct Team: Equatable, Sendable, Decodable {
    public var id: String
    public var key: String
    public var name: String
    public var accent: String
    public var emoji: String
    public var archived: Bool

    public init(id: String, key: String, name: String, accent: String, emoji: String, archived: Bool) {
        self.id = id
        self.key = key
        self.name = name
        self.accent = accent
        self.emoji = emoji
        self.archived = archived
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        key = c.str(.key)
        name = c.str(.name)
        accent = c.str(.accent)
        emoji = c.str(.emoji)
        archived = c.bool(.archived)
    }

    private enum CodingKeys: String, CodingKey {
        case id, key, name, accent, emoji, archived
    }
}
