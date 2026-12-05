import Foundation

/// The list envelope every `list --json` prints. Keys are exactly as the
/// contract names them: `page`, `perPage`, `totalItems`, `totalPages` are
/// camelCase, `next_cursor` is snake_case (nil when missing or empty).
public struct ListEnvelope<Item: Decodable>: Decodable {
    public var items: [Item]
    public var page: Int
    public var perPage: Int
    public var totalItems: Int
    public var totalPages: Int
    public var nextCursor: String?

    public init(items: [Item], page: Int, perPage: Int, totalItems: Int,
                totalPages: Int, nextCursor: String? = nil) {
        self.items = items
        self.page = page
        self.perPage = perPage
        self.totalItems = totalItems
        self.totalPages = totalPages
        self.nextCursor = nextCursor
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = c.list(.items)
        page = c.int(.page)
        perPage = c.int(.perPage)
        totalItems = c.int(.totalItems)
        totalPages = c.int(.totalPages)
        let cursor = c.opt(.nextCursor) ?? ""
        nextCursor = cursor.isEmpty ? nil : cursor
    }

    private enum CodingKeys: String, CodingKey {
        case items, page, perPage, totalItems, totalPages
        case nextCursor = "next_cursor"
    }
}

extension ListEnvelope: Equatable where Item: Equatable {}
extension ListEnvelope: Sendable where Item: Sendable {}
