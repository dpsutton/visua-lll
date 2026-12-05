import Foundation

// Signatures are director-provided (task 013). Workers: fill in the bodies; do not change
// names, parameters or return types. The exact strings are in
// Tests/LLLCoreTests/AcceptanceOnboardingCoreTests.swift; copy them from there.

/// Why reading a folder's lll config gave no board.
public enum FolderBoardFailure: Error, Equatable, Sendable {
    /// The path is not a directory.
    case notAFolder
    /// `lll config get team` exited 1: no team is configured there.
    case noTeam
    /// Any other non-zero exit (or -1: lll could not be started).
    case lllFailed(exitCode: Int32, reason: String?)
}

/// Plain-language text for the states a person sees. Pure functions of the state, so the
/// wording is tested once here and every view uses the same sentence.
public enum Plain {
    /// Shown when `lll` is not on this Mac.
    public static var lllMissing: String { fatalError("task 013") }

    /// One sentence under the token field: how to get a token.
    public static var tokenHint: String { fatalError("task 013") }

    /// The banner text for a board's connection; nil for `.live` and `.connecting` (nothing to say).
    /// `remote` is true for a board of a server added with a token (its login lives in its own config home).
    public static func connection(_ connection: Connection, url: String, remote: Bool) -> String? {
        fatalError("task 013")
    }

    /// What went wrong with `lll login --token -` against `url`, by exit code (6, 1, 2, -1, other).
    public static func loginFailure(exitCode: Int32, reason: String?, url: String) -> String {
        fatalError("task 013")
    }

    public static func folderFailure(_ failure: FolderBoardFailure) -> String {
        fatalError("task 013")
    }
}
