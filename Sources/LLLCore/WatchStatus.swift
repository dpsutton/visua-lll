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

    public static func parse(stderrLine: String) -> WatchStatus {
        let trimmed = stderrLine.trimmingCharacters(in: .whitespacesAndNewlines)
        let cursorPrefix = "watch: cursor "
        let reconnectFailedPrefix = "realtime: reconnect failed: "
        if trimmed.hasPrefix("watch: ready") {
            return .ready
        } else if trimmed.hasPrefix(cursorPrefix) {
            return .cursor(String(trimmed.dropFirst(cursorPrefix.count)).trimmingCharacters(in: .whitespacesAndNewlines))
        } else if trimmed.hasPrefix("realtime: lll server stream lost") {
            return .reconnecting
        } else if trimmed.hasPrefix(reconnectFailedPrefix) {
            return .reconnectFailed(String(trimmed.dropFirst(reconnectFailedPrefix.count)).trimmingCharacters(in: .whitespacesAndNewlines))
        } else if trimmed.hasPrefix("realtime: reconnected") {
            return .reconnected
        } else if trimmed.hasPrefix("realtime: the server rejected this token") {
            return .tokenRejected
        } else {
            return .other(trimmed)
        }
    }
}

/// Splits a byte stream into lines. Pure. Feed it chunks as they arrive from a pipe.
public struct LineBuffer: Sendable {
    private var buffer = Data()

    public init() {}

    /// Adds a chunk and returns every COMPLETE line now available (without the trailing newline;
    /// a trailing "\r" is removed too). Bytes after the last newline are kept for the next call.
    public mutating func append(_ data: Data) -> [String] {
        buffer.append(data)
        var lines: [String] = []
        while let newline = buffer.firstIndex(of: 0x0A) {
            var line = Data(buffer[buffer.startIndex..<newline])
            if line.last == 0x0D { line.removeLast() }
            lines.append(String(decoding: line, as: UTF8.self))
            buffer.removeSubrange(buffer.startIndex...newline)
        }
        return lines
    }

    /// Call at end of stream: returns the leftover partial line, or nil if there is none.
    public mutating func finish() -> String? {
        guard !buffer.isEmpty else { return nil }
        let rest = buffer
        buffer.removeAll()
        return String(decoding: rest, as: UTF8.self)
    }
}
