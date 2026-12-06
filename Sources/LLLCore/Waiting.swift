import Foundation

// Signatures are director-provided (task 017). Workers: fill in the bodies only.

/// The label an agent puts on an issue while it waits for its director (tasks/PROTOCOL.md).
public let needsDirectorLabel = "needs-director"

/// Open issues carrying `needsDirectorLabel` (matched on `labelNames`, case-insensitive),
/// sorted by `lastActivity` newest first (nil last), then `number`.
public func waitingOnDirector(_ state: BoardState) -> [Issue] { fatalError("task 017") }
