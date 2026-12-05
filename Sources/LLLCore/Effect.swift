import Foundation

/// What the planner wants the session to do about a watch event.
public enum Effect: Equatable, Sendable {
    case refetch(key: String)
    case remove(issueID: String)
}
