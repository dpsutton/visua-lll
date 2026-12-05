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
    public static var lllMissing: String {
        "lll is not installed on this Mac. In a terminal: brew install escherize/lll/lll — then press ⌘R."
    }

    /// One sentence under the token field: how to get a token.
    public static var tokenHint: String {
        "Ask the board’s owner for a read-only invite (lll invite create --team KEY --read-only), open the link, then copy the token from “Show my CLI login”."
    }

    /// The banner text for a board's connection; nil for `.live` and `.connecting` (nothing to say).
    /// `remote` is true for a board of a server added with a token (its login lives in its own config home).
    public static func connection(_ connection: Connection, url: String, remote: Bool) -> String? {
        switch connection {
        case .live, .connecting:
            return nil
        case .reconnecting:
            return "Connection to \(url) lost. Reconnecting."
        case .offline(let diagnostic):
            let reason = diagnostic?.reason ?? "no answer"
            return "The lll server at \(url) is not answering (\(reason)). If it runs on this Mac, start it with lll up in the project folder; the app keeps retrying."
        case .needsLogin:
            if remote {
                return "The saved login for \(url) no longer works. Remove this server and add it again with a fresh token."
            }
            return "This Mac is not logged in to \(url). Add it as a remote server with a token (Boards ▸ Add Board…), or run lll login --url \(url) in a terminal and press ⌘R."
        }
    }

    /// What went wrong with `lll login --token -` against `url`, by exit code (6, 1, 2, -1, other).
    public static func loginFailure(exitCode: Int32, reason: String?, url: String) -> String {
        switch exitCode {
        case 6:
            return "\(url) did not accept that token. Copy it again from “Show my CLI login”, or ask for a new invite."
        case 1:
            return "Could not reach \(url). Check the address (including the port) and that the server is running."
        case 2:
            return "The address must start with http:// or https://, and the token cannot be empty."
        case -1:
            return "lll could not be started."
        default:
            if let reason, !reason.isEmpty {
                return "lll exited with code \(exitCode) (\(reason))."
            }
            return "lll exited with code \(exitCode)."
        }
    }

    public static func folderFailure(_ failure: FolderBoardFailure) -> String {
        switch failure {
        case .notAFolder:
            return "That is not a folder."
        case .noTeam:
            return "No lll team is configured in that folder (no .lll.toml with a team line). Run lll attach there first."
        case .lllFailed(let exitCode, let reason):
            if let reason, !reason.isEmpty {
                return "lll could not read that folder’s config: exit \(exitCode) (\(reason))."
            }
            return "lll could not read that folder’s config: exit \(exitCode)."
        }
    }
}
