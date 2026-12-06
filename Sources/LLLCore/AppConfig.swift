import Foundation

// Signatures are director-provided (task 013). Workers: fill in the bodies; do not change
// names, parameters or return types. Pure: no file IO here (the store is in LLLClient).

/// What the app remembers between launches: one small JSON file, `~/.config/visua-lll/config.json`.
/// The app never stores a token; remote logins live in lll's own files under the server's config home.
public struct AppConfig: Codable, Equatable, Sendable {
    /// A project folder the user added. `apiURL` and `teamKey` are what `lll config get` answered
    /// in that folder when it was added; they are refreshed on every refresh and kept when that fails.
    public struct Folder: Codable, Equatable, Sendable {
        public var path: String
        public var apiURL: String
        public var teamKey: String
        public init(path: String, apiURL: String, teamKey: String) { self.path = path; self.apiURL = apiURL; self.teamKey = teamKey }
    }

    /// A server added with a pasted token (decision D12). Its lll config home is
    /// `<visua-lll config dir>/servers/<id>`; the token lives there, written by `lll login`.
    public struct RemoteServer: Codable, Equatable, Sendable, Identifiable {
        public var id: String
        public var url: String
        public init(id: String, url: String) { self.id = id; self.url = url }
    }

    public var folders: [Folder] = []
    public var servers: [RemoteServer] = []
    /// `BoardRef.id` values the sidebar does not show.
    public var hiddenBoards: [String] = []
    /// `BoardRef.id` values in the user's order (reserved for VIS-14; not surfaced in task 013).
    public var boardOrder: [String] = []
    /// The built-in rules (task 026). A config written before task 026 decodes with `.defaults`.
    public var rules: RuleSettings = .defaults

    public init() {}

    /// Lenient: every key optional (missing means empty); unknown keys ignored. Standard JSONDecoder.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        folders = try c.decodeIfPresent([Folder].self, forKey: .folders) ?? []
        servers = try c.decodeIfPresent([RemoteServer].self, forKey: .servers) ?? []
        hiddenBoards = try c.decodeIfPresent([String].self, forKey: .hiddenBoards) ?? []
        boardOrder = try c.decodeIfPresent([String].self, forKey: .boardOrder) ?? []
        rules = try c.decodeIfPresent(RuleSettings.self, forKey: .rules) ?? .defaults
    }

    private enum CodingKeys: String, CodingKey {
        case folders, servers, hiddenBoards, boardOrder, rules
    }

    /// JSON with `.prettyPrinted` and `.sortedKeys`.
    public func encode() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    /// `JSONDecoder` of `init(from:)` above.
    public static func decode(_ data: Data) throws -> AppConfig {
        try JSONDecoder().decode(AppConfig.self, from: data)
    }

    /// Trims whitespace, drops one trailing "/", and requires an `http://` or `https://` prefix
    /// followed by at least one character; anything else is nil.
    public static func normalizeServerURL(_ text: String) -> String? {
        var url = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if url.hasSuffix("/") {
            url.removeLast()
        }
        guard url.hasPrefix("http://") || url.hasPrefix("https://") else { return nil }
        let prefix = url.hasPrefix("https://") ? "https://" : "http://"
        let rest = url.dropFirst(prefix.count)
        guard !rest.isEmpty else { return nil }
        return url
    }

    // Pure edits: each returns a new config; none changes the order of what it keeps.

    /// Replaces the folder with the same `path` if there is one, else appends.
    public func adding(folder: Folder) -> AppConfig {
        var copy = self
        if let index = copy.folders.firstIndex(where: { $0.path == folder.path }) {
            copy.folders[index] = folder
        } else {
            copy.folders.append(folder)
        }
        return copy
    }
    public func removing(folderPath: String) -> AppConfig {
        var copy = self
        copy.folders.removeAll { $0.path == folderPath }
        return copy
    }
    /// Replaces the server with the same `id` if there is one, else appends.
    public func adding(server: RemoteServer) -> AppConfig {
        var copy = self
        if let index = copy.servers.firstIndex(where: { $0.id == server.id }) {
            copy.servers[index] = server
        } else {
            copy.servers.append(server)
        }
        return copy
    }
    public func removing(serverID: String) -> AppConfig {
        var copy = self
        copy.servers.removeAll { $0.id == serverID }
        return copy
    }
    /// Adds `boardID` to `hiddenBoards` once (no duplicates).
    public func hiding(_ boardID: String) -> AppConfig {
        var copy = self
        if !copy.hiddenBoards.contains(boardID) {
            copy.hiddenBoards.append(boardID)
        }
        return copy
    }
    public func unhiding(_ boardID: String) -> AppConfig {
        var copy = self
        copy.hiddenBoards.removeAll { $0 == boardID }
        return copy
    }
}
