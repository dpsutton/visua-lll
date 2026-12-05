import Foundation

public struct Snippet: Equatable, Sendable, Decodable {
    public var label: String
    public var lines: [String]

    public init(label: String, lines: [String]) {
        self.label = label
        self.lines = lines
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        label = c.str(.label)
        lines = c.list(.lines)
    }

    private enum CodingKeys: String, CodingKey {
        case label, lines
    }
}

public struct SearchHit: Equatable, Sendable, Decodable {
    public var group: String
    public var kind: String
    public var title: String
    public var state: String
    public var score: Double
    public var snippets: [Snippet]

    public init(group: String, kind: String, title: String, state: String,
                score: Double, snippets: [Snippet]) {
        self.group = group
        self.kind = kind
        self.title = title
        self.state = state
        self.score = score
        self.snippets = snippets
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        group = c.str(.group)
        kind = c.str(.kind)
        title = c.str(.title)
        state = c.str(.state)
        score = c.double(.score)
        snippets = c.list(.snippets)
    }

    private enum CodingKeys: String, CodingKey {
        case group, kind, title, state, score, snippets
    }
}
