import Foundation

public struct Doc: Equatable, Sendable, Decodable {
    public var id: String
    public var slug: String
    public var title: String
    public var kind: String
    public var body: String
    public var area: String
    public var confidence: String

    public init(id: String, slug: String, title: String, kind: String,
                body: String, area: String, confidence: String) {
        self.id = id
        self.slug = slug
        self.title = title
        self.kind = kind
        self.body = body
        self.area = area
        self.confidence = confidence
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        slug = c.str(.slug)
        title = c.str(.title)
        kind = c.str(.kind)
        body = c.str(.body)
        area = c.str(.area)
        confidence = c.str(.confidence)
    }

    private enum CodingKeys: String, CodingKey {
        case id, slug, title, kind, body, area, confidence
    }
}
