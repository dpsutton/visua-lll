import Foundation

/// Events applied to BoardState by `reduce`.
public enum BoardEvent: Equatable, Sendable {
    /// Full snapshot: replaces issues, members and me entirely.
    case snapshot(issues: [Issue], members: [Member], me: Identity?)
    /// One issue (from a refetch) inserted or replaced by id.
    case issueFetched(Issue)
    /// The issue whose key matches is gone (from an issue view that reports "gone").
    case issueGone(key: String)
    /// The issue with the id is removed.
    case issueRemoved(id: String)
    /// One watch event, deduped by cursor and kept newest first.
    case activity(WatchEvent)
    case connection(Connection)
}
