import Foundation

// Signatures are director-provided (task 006). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// One stderr line from `lll watch`, classified. Pure.
public enum WatchStatus: Equatable, Sendable {
    case ready                    // "watch: ready (…)"
    case cursor(String)           // "watch: cursor v1.<log>.<seq>"
    case reconnecting             // "realtime: lll server stream lost; reconnecting"
    case reconnectFailed(String)  // "realtime: reconnect failed: <message>"
    case reconnected              // "realtime: reconnected to the lll server (…)"
    case tokenRejected            // "realtime: the server rejected this token …"
    case other(String)            // anything else, verbatim

    public static func parse(stderrLine: String) -> WatchStatus { fatalError("task 006") }
}

/// Splits a byte stream into lines. Pure. Feed it chunks as they arrive from a pipe.
public struct LineBuffer: Sendable {
    public init() {}
    /// Adds a chunk and returns every COMPLETE line now available (without the trailing newline;
    /// a trailing "\r" is removed too). Bytes after the last newline are kept for the next call.
    public mutating func append(_ data: Data) -> [String] { fatalError("task 006") }
    /// Call at end of stream: returns the leftover partial line, or nil if there is none.
    public mutating func finish() -> String? { fatalError("task 006") }
}
