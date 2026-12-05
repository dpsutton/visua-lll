import Foundation
import LLLCore

// Signatures are director-provided (task 006). Workers: fill in the bodies; do not change
// names, parameters or return types. Private stored properties may be added.

/// One thing that came out of a long-lived `lll watch` child.
public enum WatchOutput: Equatable, Sendable {
    case event(WatchEvent)          // a stdout line that parsed
    case undecodable(String)        // a non-empty stdout line that did not parse
    case status(WatchStatus)        // a stderr line (a JSON diagnostic line is NOT reported as status)
    /// Always the last element, exactly once. code is -1 if the process could not be started.
    case exited(code: Int32, diagnostic: Diagnostic?)
}

/// Owns one `lll watch` child process.
public final class WatchProcess: @unchecked Sendable {
    public let invocation: Invocation
    public init(_ invocation: Invocation) { self.invocation = invocation }

    /// Starts the child and returns its output. Call once. The stream ends right after `.exited`.
    public func start() -> AsyncStream<WatchOutput> { fatalError("task 006") }

    /// Terminates the child if it is running. Safe to call more than once and before start().
    public func stop() { fatalError("task 006") }
}
