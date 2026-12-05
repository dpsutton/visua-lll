import Foundation

/// The pure board state: issues and members by id, who me is, the activity
/// log (newest first), the connection state and the last seen cursor.
public struct BoardState: Equatable, Sendable {
    public var issues: [String: Issue]
    public var members: [String: Member]
    public var me: Identity?
    public var activity: [WatchEvent]
    public var connection: Connection
    public var lastCursor: String?

    public static let activityLimit = 500

    public init() {
        issues = [:]
        members = [:]
        me = nil
        activity = []
        connection = .connecting
        lastCursor = nil
    }
}
