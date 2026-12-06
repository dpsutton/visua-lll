import Foundation

// Signatures are director-provided (task 017). Workers: fill in the bodies only.

/// The label an agent puts on an issue while it waits for its director (tasks/PROTOCOL.md).
public let needsDirectorLabel = "needs-director"

/// Open issues carrying `needsDirectorLabel` (matched on `labelNames`, case-insensitive),
/// sorted by `lastActivity` newest first (nil last), then `number`.
public func waitingOnDirector(_ state: BoardState) -> [Issue] {
    let issues = state.issues.values.filter { issue in
        issue.state.isOpen && issue.labelNames.contains { $0.caseInsensitiveCompare(needsDirectorLabel) == .orderedSame }
    }
    return issues.sorted { a, b in
        switch (a.lastActivity, b.lastActivity) {
        case let (x?, y?):
            if x != y { return x > y }
            return a.number < b.number
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            return a.number < b.number
        }
    }
}
