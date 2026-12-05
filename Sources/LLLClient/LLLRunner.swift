import Foundation
import LLLCore

// Signatures are director-provided (task 006). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// The outcome of one finished `lll` command.
public struct RunResult: Equatable, Sendable {
    /// The process exit code; -1 when the process could not be started at all.
    public var exitCode: Int32
    public var stdout: Data
    public var stderr: String
    public init(exitCode: Int32, stdout: Data, stderr: String) {
        self.exitCode = exitCode; self.stdout = stdout; self.stderr = stderr
    }
    /// The `--json-errors` diagnostic from the last stderr line, if any.
    public var diagnostic: Diagnostic? { Diagnostic.parse(stderr: stderr) }
}

public enum LLLRunner {
    /// Runs the command to completion. Never throws and never blocks the caller's thread:
    /// a launch failure is reported as exitCode -1 with the error text in `stderr`.
    public static func run(_ invocation: Invocation) async -> RunResult { fatalError("task 006") }
}
