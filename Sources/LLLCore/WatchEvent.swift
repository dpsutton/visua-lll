import Foundation

/// One decoded `lll watch --json` event line.
public struct WatchEvent: Equatable, Sendable, Decodable {
    public var cursor: String
    public var topic: String
    public var action: String
    public var key: String
    public var author: String
    public var authorName: String
    public var authorKind: String
    public var agent: String
    public var seq: Int
    public var created: Date?
    public var changes: [String: Change]
    public var recordID: String?

    public init(cursor: String, topic: String, action: String, key: String,
                author: String, authorName: String, authorKind: String, agent: String,
                seq: Int, created: Date?, changes: [String: Change], recordID: String?) {
        self.cursor = cursor
        self.topic = topic
        self.action = action
        self.key = key
        self.author = author
        self.authorName = authorName
        self.authorKind = authorKind
        self.agent = agent
        self.seq = seq
        self.created = created
        self.changes = changes
        self.recordID = recordID
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cursor = c.str(.cursor)
        topic = c.str(.topic)
        action = c.str(.action)
        key = c.str(.key)
        author = c.str(.author)
        authorName = c.str(.authorName)
        authorKind = c.str(.authorKind)
        agent = c.str(.agent)
        seq = c.int(.seq)
        created = c.date(.created)
        changes = c.dict(.changes)

        // recordID: the `id` inside the `record` object, nil when absent.
        let record = (try? c.decodeIfPresent(Record.self, forKey: .record))
        if let record = record, !record.id.isEmpty {
            recordID = record.id
        } else {
            recordID = nil
        }
    }

    /// nil for an empty line, for non-JSON, and for JSON without a non-empty
    /// cursor or topic.
    public static func parse(line: String) -> WatchEvent? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let data = trimmed.data(using: .utf8) else { return nil }
        guard let event = try? LLLJSON.decode(WatchEvent.self, from: data) else { return nil }
        guard !event.cursor.isEmpty, !event.topic.isEmpty else { return nil }
        return event
    }

    private enum CodingKeys: String, CodingKey {
        case cursor, topic, action, key, author, agent, seq, created, changes, record
        case authorName = "author_name"
        case authorKind = "author_kind"
    }

    private struct Record: Decodable {
        let id: String

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Keys.self)
            id = c.str(.id)
        }

        private enum Keys: String, CodingKey {
            case id
        }
    }
}
