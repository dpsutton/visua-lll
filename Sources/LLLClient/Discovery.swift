import Foundation
import LLLCore

// Signatures are director-provided (task 008). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// What one server answered when asked for its teams.
public struct ServerBoards: Equatable, Sendable {
    public var url: String
    public var teams: [Team]
    public var failure: CommandFailure?
    public init(url: String, teams: [Team], failure: CommandFailure?) { self.url = url; self.teams = teams; self.failure = failure }
    /// One board per non-archived team.
    public var boards: [BoardRef] { teams.filter { !$0.archived }.map { BoardRef(apiURL: url, teamKey: $0.key) } }
}

/// Finding the lll binary, the servers this machine knows, and their boards (decision D3).
public enum Discovery {
    /// The first of these that is an executable file: /opt/homebrew/bin/lll, /usr/local/bin/lll,
    /// then "<dir>/lll" for each directory in environment["PATH"]. nil when none exists.
    public static func locateLLL(environment: [String: String]) -> String? { fatalError("task 008") }

    /// Reads lll.toml and logins.toml from `LLLConfigFiles.directory(environment:home:)` and returns
    /// `LLLConfigFiles.serverURLs`. A missing or unreadable file counts as absent. Never throws.
    public static func serverURLs(environment: [String: String], home: String) -> [String] { fatalError("task 008") }

    /// Runs `team list` on every URL at the same time. The result has one entry per URL, in the same order.
    public static func boards(urls: [String], builder: LLLCommandBuilder) async -> [ServerBoards] { fatalError("task 008") }
}
