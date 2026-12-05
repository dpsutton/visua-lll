import Foundation

/// Applies one board event to the pure state. Nothing is read from the
/// clock, the environment, or globals: the event is the whole input.
///
/// - snapshot:      replaces issues, members and me entirely; leaves activity,
///                  lastCursor and connection alone.
/// - issueFetched:  inserts or replaces by issue id.
/// - issueGone:     removes the issue whose key matches (no change if none).
/// - issueRemoved:  removes by id (no change if absent).
/// - activity:      dedupes by cursor (at-least-once delivery); otherwise the
///                  event goes at the front, the list is cut to `activityLimit`,
///                  and `lastCursor` becomes the event's cursor.
/// - connection:    sets connection.
public func reduce(_ state: BoardState, _ event: BoardEvent) -> BoardState {
    switch event {
    case .snapshot(let issues, let members, let me):
        var s = state
        s.issues = [:]
        for issue in issues { s.issues[issue.id] = issue }
        s.members = [:]
        for member in members { s.members[member.id] = member }
        s.me = me
        return s

    case .issueFetched(let issue):
        var s = state
        s.issues[issue.id] = issue
        return s

    case .issueGone(let key):
        var s = state
        s.issues = s.issues.filter { $0.value.key != key }
        return s

    case .issueRemoved(let id):
        var s = state
        s.issues.removeValue(forKey: id)
        return s

    case .activity(let event):
        if state.activity.contains(where: { $0.cursor == event.cursor }) {
            return state
        }
        var s = state
        s.activity.insert(event, at: 0)
        if s.activity.count > BoardState.activityLimit {
            s.activity = Array(s.activity.prefix(BoardState.activityLimit))
        }
        s.lastCursor = event.cursor
        return s

    case .connection(let connection):
        var s = state
        s.connection = connection
        return s
    }
}

/// Turns a watch event into effects. Never looks inside the event's record
/// beyond recordID (D4: events are notices; the CLI is re-asked for the data).
public func plan(_ event: WatchEvent) -> [Effect] {
    if event.topic == "issues" && event.action == "delete", let recordID = event.recordID {
        return [.remove(issueID: recordID)]
    }
    if !event.key.isEmpty {
        return [.refetch(key: event.key)]
    }
    return []
}
