import Foundation

public struct IssueRef: Equatable, Sendable, Decodable {
    public var id: String
    public var key: String
    public var title: String
    public var state: IssueState

    public init(id: String, key: String, title: String, state: IssueState) {
        self.id = id
        self.key = key
        self.title = title
        self.state = state
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        key = c.str(.key)
        title = c.str(.title)
        state = IssueState(rawValue: c.str(.state))
    }

    private enum CodingKeys: String, CodingKey {
        case id, key, title, state
    }
}
