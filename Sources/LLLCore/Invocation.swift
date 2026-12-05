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
/// One builder per lll config home: `configHome` nil uses the machine's own lll login; a remote
/// server added with a token gets `with(configHome:)` (decision D12).
public struct LLLCommandBuilder: Sendable {
    public var executable: String
    public var baseEnvironment: [String: String]
    public var home: String
    /// When set, every invocation runs with `LLL_CONFIG_HOME` = this path (task 013).
    public var configHome: String?
    public init(executable: String, baseEnvironment: [String: String], home: String, configHome: String? = nil) {
        self.executable = executable; self.baseEnvironment = baseEnvironment; self.home = home; self.configHome = configHome
    }

    /// The same builder for another config home (nil: the machine's own).
    public func with(configHome: String?) -> LLLCommandBuilder {
        LLLCommandBuilder(executable: executable, baseEnvironment: baseEnvironment, home: home, configHome: configHome)
    }

    /// The shared environment for invocations that must not carry `LLL_URL`: the stripped
    /// parent environment (same strip as `make`), `LLL_AUTO_UPDATE=0`, and `LLL_CONFIG_HOME`
    /// only when this builder has a config home.
    private func baseEnvironmentStripped() -> [String: String] {
        let strippedKeys: Set<String> = ["LLL_TOKEN", "LLL_TEAM", "LLL_WEB_URL", "LLL_SORT", "LLL_AGENT", "LLL_URL"]
        var environment = baseEnvironment.filter { !strippedKeys.contains($0.key) }
        environment["LLL_AUTO_UPDATE"] = "0"
        if let configHome {
            environment["LLL_CONFIG_HOME"] = configHome
        }
        return environment
    }

    /// `lll --json-errors config get KEY`, run IN `folder` (the working directory is the point:
    /// lll reads the folder's .lll.toml). Same stripped environment as `make`, but NO `LLL_URL`
    /// (it would outrank the file) and `LLL_CONFIG_HOME` only when `configHome` is set.
    public func configGet(key: String, in folder: String) -> Invocation {
        Invocation(executable: executable,
                   arguments: ["--json-errors", "config", "get", key],
                   environment: baseEnvironmentStripped(),
                   workingDirectory: folder)
    }

    /// `lll --json-errors login --url URL --token -` from `home` (a neutral directory), token on stdin.
    /// Same environment rules as `configGet` (no `LLL_URL`; `LLL_CONFIG_HOME` when set).
    public func login(url: String) -> Invocation {
        Invocation(executable: executable,
                   arguments: ["--json-errors", "login", "--url", url, "--token", "-"],
                   environment: baseEnvironmentStripped(),
                   workingDirectory: home)
    }

    /// The general form. `team` nil means no `--team` flag (whoami and team list reject it).
    /// Task 013: when `configHome` is set, the environment also gets `LLL_CONFIG_HOME` = configHome.
    public func make(apiURL: String, team: String?, _ arguments: [String]) -> Invocation {
        var environment = baseEnvironmentStripped()
        environment["LLL_URL"] = apiURL
        var args = ["--json-errors"] + arguments
        if let team {
            args += ["--team", team]
        }
        return Invocation(executable: executable, arguments: args, environment: environment, workingDirectory: home)
    }

    public func teamList(apiURL: String) -> Invocation {
        make(apiURL: apiURL, team: nil, ["team", "list", "--json"])
    }
    public func whoami(apiURL: String) -> Invocation {
        make(apiURL: apiURL, team: nil, ["whoami", "--json"])
    }
    public func memberList(apiURL: String) -> Invocation {
        make(apiURL: apiURL, team: nil, ["member", "list", "--json"])
    }
    public func issueList(_ board: BoardRef, page: Int) -> Invocation {
        make(apiURL: board.apiURL, team: board.teamKey, ["issue", "list", "--json", "--limit", "500", "--page", String(page)])
    }
    public func issueView(_ board: BoardRef, key: String) -> Invocation {
        make(apiURL: board.apiURL, team: board.teamKey, ["issue", "view", key, "--json"])
    }
    public func watch(_ board: BoardRef, after cursor: String?) -> Invocation {
        var args = ["watch", "--json", "--activity"]
        if let cursor {
            args += ["--after", cursor]
        }
        return make(apiURL: board.apiURL, team: board.teamKey, args)
    }
    public func search(_ board: BoardRef, text: String) -> Invocation {
        make(apiURL: board.apiURL, team: board.teamKey, ["search", text, "--json"])
    }
    public func docRaw(_ board: BoardRef, slug: String) -> Invocation {
        make(apiURL: board.apiURL, team: board.teamKey, ["doc", "view", slug, "--raw"])
    }
}

/// Pure helpers for lll's config files (decision D3). No file IO here.
public enum LLLConfigFiles {
    /// The directory that holds lll.toml and logins.toml.
    public static func directory(environment: [String: String], home: String) -> String {
        var base: String?
        for key in ["LLL_CONFIG_HOME", "XDG_CONFIG_HOME"] {
            if let value = environment[key], !value.isEmpty {
                base = value
                break
            }
        }
        return (base ?? (home + "/.config")) + "/lll"
    }
    /// Server URLs this machine is logged in to. Never returns a token.
    /// Strip one pair of surrounding quotes if present, either `"` or `'`.
    private static func stripQuotes(_ s: String) -> String {
        guard s.count >= 2 else { return s }
        let first = s.first!
        let last = s.last!
        if (first == "\"" && last == "\"") || (first == "'" && last == "'") {
            return String(s.dropFirst().dropLast())
        }
        return s
    }

    /// Parses a tiny line-based TOML subset: one key/value pair per line.
    private static func lines(of text: String?) -> [(key: String, value: String)] {
        guard let text else { return [] }
        var out: [(key: String, value: String)] = []
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = stripQuotes(String(line[..<eq]).trimmingCharacters(in: .whitespaces))
            let value = stripQuotes(String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces))
            out.append((key: key, value: value))
        }
        return out
    }

    public static func serverURLs(homeTOML: String?, loginsTOML: String?) -> [String] {
        var urls: [String] = []
        func add(_ url: String) {
            if url.isEmpty { return }
            var u = url
            if u.hasSuffix("/") { u.removeLast() }
            if !urls.contains(u) { urls.append(u) }
        }
        for (key, value) in lines(of: homeTOML) where key == "url" {
            add(value)
        }
        for (key, _) in lines(of: loginsTOML) where key.hasPrefix("http://") || key.hasPrefix("https://") {
            add(key)
        }
        return urls
    }
}
