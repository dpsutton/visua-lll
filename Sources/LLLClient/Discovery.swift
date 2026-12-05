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
    public static func locateLLL(environment: [String: String]) -> String? {
        var candidates = ["/opt/homebrew/bin/lll", "/usr/local/bin/lll"]
        if let path = environment["PATH"] {
            for dir in path.split(separator: ":") where !dir.isEmpty {
                candidates.append(String(dir) + "/lll")
            }
        }
        let fileManager = FileManager.default
        for candidate in candidates where fileManager.isExecutableFile(atPath: candidate) {
            return candidate
        }
        return nil
    }

    /// Reads lll.toml and logins.toml from `LLLConfigFiles.directory(environment:home:)` and returns
    /// `LLLConfigFiles.serverURLs`. A missing or unreadable file counts as absent. Never throws.
    public static func serverURLs(environment: [String: String], home: String) -> [String] {
        let dir = LLLConfigFiles.directory(environment: environment, home: home)
        let homeTOML = try? String(contentsOfFile: dir + "/lll.toml", encoding: .utf8)
        let loginsTOML = try? String(contentsOfFile: dir + "/logins.toml", encoding: .utf8)
        return LLLConfigFiles.serverURLs(homeTOML: homeTOML, loginsTOML: loginsTOML)
    }

    /// Runs `team list` on every URL at the same time. The result has one entry per URL, in the same order.
    public static func boards(urls: [String], builder: LLLCommandBuilder) async -> [ServerBoards] {
        await withTaskGroup(of: (Int, ServerBoards).self) { group in
            for (index, url) in urls.enumerated() {
                group.addTask {
                    let result = await LLLRunner.run(builder.teamList(apiURL: url))
                    if result.exitCode != 0 {
                        return (index, ServerBoards(url: url, teams: [],
                                                    failure: CommandFailure(exitCode: result.exitCode, diagnostic: result.diagnostic)))
                    }
                    do {
                        let envelope = try LLLJSON.decode(ListEnvelope<Team>.self, from: result.stdout)
                        return (index, ServerBoards(url: url, teams: envelope.items, failure: nil))
                    } catch {
                        return (index, ServerBoards(url: url, teams: [],
                                                    failure: CommandFailure(exitCode: 0, diagnostic: nil)))
                    }
                }
            }
            var out: [ServerBoards?] = Array(repeating: nil, count: urls.count)
            for await (index, boards) in group { out[index] = boards }
            return out.compactMap { $0 }
        }
    }
}
