import Foundation

// Signatures are director-provided (task 005). Workers: fill in the bodies; do not change
// names, parameters or return types. Rules: docs/DECISIONS.md D2 and D3, and the task file.

/// A board is (API URL, team key).
public struct BoardRef: Hashable, Sendable, Codable {
    public var apiURL: String
    public var teamKey: String
    public init(apiURL: String, teamKey: String) { self.apiURL = apiURL; self.teamKey = teamKey }
    public var id: String { apiURL + "#" + teamKey }
}

/// Everything needed to start one `lll` process. Built here, run by LLLClient.
public struct Invocation: Equatable, Sendable {
    public var executable: String
    public var arguments: [String]
    public var environment: [String: String]
    public var workingDirectory: String
    public init(executable: String, arguments: [String], environment: [String: String], workingDirectory: String) {
        self.executable = executable; self.arguments = arguments
        self.environment = environment; self.workingDirectory = workingDirectory
    }
}

/// Builds invocations for one machine: where `lll` is, the parent environment, the home directory.
public struct LLLCommandBuilder: Sendable {
    public var executable: String
    public var baseEnvironment: [String: String]
    public var home: String
    public init(executable: String, baseEnvironment: [String: String], home: String) {
        self.executable = executable; self.baseEnvironment = baseEnvironment; self.home = home
    }

    /// The general form. `team` nil means no `--team` flag (whoami and team list reject it).
    public func make(apiURL: String, team: String?, _ arguments: [String]) -> Invocation { fatalError("task 005") }

    public func teamList(apiURL: String) -> Invocation { fatalError("task 005") }
    public func whoami(apiURL: String) -> Invocation { fatalError("task 005") }
    public func memberList(apiURL: String) -> Invocation { fatalError("task 005") }
    public func issueList(_ board: BoardRef, page: Int) -> Invocation { fatalError("task 005") }
    public func issueView(_ board: BoardRef, key: String) -> Invocation { fatalError("task 005") }
    public func watch(_ board: BoardRef, after cursor: String?) -> Invocation { fatalError("task 005") }
    public func search(_ board: BoardRef, text: String) -> Invocation { fatalError("task 005") }
    public func docRaw(_ board: BoardRef, slug: String) -> Invocation { fatalError("task 005") }
}

/// Pure helpers for lll's config files (decision D3). No file IO here.
public enum LLLConfigFiles {
    /// The directory that holds lll.toml and logins.toml.
    public static func directory(environment: [String: String], home: String) -> String { fatalError("task 005") }
    /// Server URLs this machine is logged in to. Never returns a token.
    public static func serverURLs(homeTOML: String?, loginsTOML: String?) -> [String] { fatalError("task 005") }
}
