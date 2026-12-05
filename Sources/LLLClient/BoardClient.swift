import Foundation
import LLLCore

// Signatures are director-provided (task 007). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// Why a one-shot command gave no value.
public struct CommandFailure: Error, Equatable, Sendable {
    public var exitCode: Int32
    public var diagnostic: Diagnostic?
    public init(exitCode: Int32, diagnostic: Diagnostic?) { self.exitCode = exitCode; self.diagnostic = diagnostic }
}

/// One-shot reads for one board. Stateless; every call runs one or more `lll` commands.
public struct BoardClient: Sendable {
    public var board: BoardRef
    public var builder: LLLCommandBuilder
    public init(board: BoardRef, builder: LLLCommandBuilder) { self.board = board; self.builder = builder }

    /// Every issue of the board: `issue list` page 1, 2, … until `page >= totalPages` (or an empty page).
    public func allIssues() async -> Result<[Issue], CommandFailure> { fatalError("task 007") }
    public func members() async -> Result<[Member], CommandFailure> { fatalError("task 007") }
    public func whoami() async -> Result<Identity, CommandFailure> { fatalError("task 007") }
    /// `.success(nil)` means the issue does not exist (exit code 3).
    public func issueDetail(key: String) async -> Result<IssueDetail?, CommandFailure> { fatalError("task 007") }
    public func search(_ text: String) async -> Result<[SearchHit], CommandFailure> { fatalError("task 007") }
    /// The raw Markdown body of a doc.
    public func docBody(slug: String) async -> Result<String, CommandFailure> { fatalError("task 007") }
}
