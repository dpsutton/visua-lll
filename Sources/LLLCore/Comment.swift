import Foundation

public struct Comment: Equatable, Sendable, Decodable {
    public var id: String
    public var issue: String
    public var author: String
    public var authorName: String
    public var authorKind: String
    public var agent: String
    public var body: String
    public var serverRecord: Bool
    public var created: Date?
    public var updated: Date?

    public init(id: String, issue: String, author: String, authorName: String,
                authorKind: String, agent: String, body: String,
                serverRecord: Bool, created: Date?, updated: Date?) {
        self.id = id
        self.issue = issue
        self.author = author
        self.authorName = authorName
        self.authorKind = authorKind
        self.agent = agent
        self.body = body
        self.serverRecord = serverRecord
        self.created = created
        self.updated = updated
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        issue = c.str(.issue)
        author = c.str(.author)
        authorName = c.str(.authorName)
        authorKind = c.str(.authorKind)
        agent = c.str(.agent)
        body = c.str(.body)
        serverRecord = c.bool(.serverRecord)
        created = c.date(.created)
        updated = c.date(.updated)
    }

    private enum CodingKeys: String, CodingKey {
        case id, issue, author, agent, body, created, updated
        case authorName = "author_name"
        case authorKind = "author_kind"
        case serverRecord = "server_record"
    }
}
