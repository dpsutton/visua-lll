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

    public init() {}

    /// Lenient: every key optional (missing means empty); unknown keys ignored. Standard JSONDecoder.
    public init(from decoder: Decoder) throws {
        fatalError("task 013")
    }

    /// JSON with `.prettyPrinted` and `.sortedKeys`.
    public func encode() throws -> Data {
        fatalError("task 013")
    }

    /// `JSONDecoder` of `init(from:)` above.
    public static func decode(_ data: Data) throws -> AppConfig {
        fatalError("task 013")
    }

    /// Trims whitespace, drops one trailing "/", and requires an `http://` or `https://` prefix
    /// followed by at least one character; anything else is nil.
    public static func normalizeServerURL(_ text: String) -> String? {
        fatalError("task 013")
    }

    // Pure edits: each returns a new config; none changes the order of what it keeps.

    /// Replaces the folder with the same `path` if there is one, else appends.
    public func adding(folder: Folder) -> AppConfig { fatalError("task 013") }
    public func removing(folderPath: String) -> AppConfig { fatalError("task 013") }
    /// Replaces the server with the same `id` if there is one, else appends.
    public func adding(server: RemoteServer) -> AppConfig { fatalError("task 013") }
    public func removing(serverID: String) -> AppConfig { fatalError("task 013") }
    /// Adds `boardID` to `hiddenBoards` once (no duplicates).
    public func hiding(_ boardID: String) -> AppConfig { fatalError("task 013") }
    public func unhiding(_ boardID: String) -> AppConfig { fatalError("task 013") }
}
