import Foundation
import Observation
import LLLCore

// Signatures are director-provided (task 010). Workers: fill in the bodies; do not change
// names, parameters or return types. Private stored properties and methods may be added.

/// Everything the window shows: the discovered boards, each with its live session.
/// The app target only renders this; it holds no logic of its own.
@MainActor
@Observable
public final class Workbench {
    public struct Entry: Identifiable {
        public let ref: BoardRef
        public var name: String          // the team's name, or its key when the name is empty
        public let session: BoardSession
        /// Task 013: the `AppConfig.RemoteServer.id` this board came through, nil for a board reached
        /// with the machine's own lll login (discovered or added from a folder).
        public let serverID: String?
        public var id: String { ref.id }
        public init(ref: BoardRef, name: String, session: BoardSession, serverID: String? = nil) {
            self.ref = ref; self.name = name; self.session = session; self.serverID = serverID
        }
    }

    /// In discovery order (server order, then team order). Use `sorted` for display.
    public private(set) var entries: [Entry] = []
    /// What each server answered at the last refresh.
    public private(set) var servers: [ServerBoards] = []
    /// nil until located; stays nil when lll is not installed.
    public private(set) var lllPath: String?
    public private(set) var isRefreshing = false
    public private(set) var hasRefreshed = false
    /// Task 013: the persisted app state (folders, remote servers, hidden boards). Loaded in init.
    public private(set) var config: AppConfig
    /// Task 013: where `config` is saved; views may show `store.directory`.
    public let store: AppConfigStore

    @ObservationIgnored private let environment: [String: String]
    @ObservationIgnored private let home: String
    @ObservationIgnored private let builderOverride: LLLCommandBuilder?
    @ObservationIgnored private let urlsOverride: [String]?

    /// The overrides exist for tests: a builder that points at a fake lll, a fixed server list, and a
    /// store in a temporary directory. `store` nil means `AppConfigStore.defaultDirectory(environment:home:)`.
    /// `config` is `store.load()` at init.
    public init(environment: [String: String], home: String,
                builderOverride: LLLCommandBuilder? = nil, urlsOverride: [String]? = nil,
                store: AppConfigStore? = nil) {
        self.environment = environment
        self.home = home
        self.builderOverride = builderOverride
        self.urlsOverride = urlsOverride
        // task 013: make these `AppConfigStore.defaultDirectory(environment: environment, home: home)` and `s.load()`
        // once AppConfigStore is implemented (placeholders so earlier tests keep running against the stubs).
        let s = store ?? AppConfigStore(directory: URL(fileURLWithPath: home).appendingPathComponent(".config/visua-lll"))
        self.store = s
        self.config = AppConfig()
    }

    // MARK: - Task 013: onboarding

    /// `FolderBoards.resolve`; on success stores an `AppConfig.Folder` (replacing one with the same path),
    /// saves, refreshes, and returns the board (so the view can select it). The failure is returned as is.
    public func addFolder(_ path: String) async -> Result<BoardRef, FolderBoardFailure> { fatalError("task 013") }
    /// Removes the folder from `config`, saves, refreshes (entries of a URL nobody lists any more are stopped and dropped).
    public func removeFolder(_ path: String) async { fatalError("task 013") }
    /// `AppConfig.normalizeServerURL`; nil -> `CommandFailure(exitCode: 2, diagnostic: nil)` without running anything.
    /// The server is the existing one with that URL, else a new one (id: 8 lowercase hex characters of a UUID).
    /// `ServerLogin.login` into `store.configHome(for:)`; on failure nothing is stored (a new folder is removed
    /// again) and the failure is returned; on success the server is stored, saved, and `refresh()` runs. nil = success.
    public func addServer(url: String, token: String) async -> CommandFailure? { fatalError("task 013") }
    /// Stops and drops the server's entries, removes it from `config`, deletes its files, saves.
    public func removeServer(id: String) async { fatalError("task 013") }
    /// `config.hiding(_:)` / `unhiding(_:)`, then save. Sessions keep running (cheap, and unhide is instant).
    public func hide(boardID: String) { fatalError("task 013") }
    public func unhide(boardID: String) { fatalError("task 013") }
    /// The hidden entries, in `entries` order (for an "unhide" list).
    public var hidden: [Entry] { fatalError("task 013") }

    /// Discovers boards and reconciles `entries`: new boards get a started session; boards that a
    /// reachable server no longer lists are stopped and removed; boards of an unreachable server are kept.
    /// Existing sessions are never recreated. Calls made while a refresh is running return at once.
    ///
    /// Task 013 extends the server list, in this order:
    ///   1. `urlsOverride ?? Discovery.serverURLs(...)`, each with `builder` (the machine's own login)
    ///   2. every `config.folders` entry's `apiURL` not already listed, with `builder`
    ///      (first re-resolve each folder with `FolderBoards.resolve`; on success update the stored
    ///      apiURL/teamKey and save; on failure keep the stored values)
    ///   3. every `config.servers` entry, with `builder.with(configHome: store.configHome(for: server))`;
    ///      its entries carry `serverID`.
    /// `Discovery.boards(urls:builder:)` is called once per distinct builder. `servers` holds all answers
    /// in that order. An entry whose URL is in no list any more (a removed folder or server) is stopped and dropped.
    public func refresh() async {
        if isRefreshing { return }
        isRefreshing = true
        defer { isRefreshing = false; hasRefreshed = true }

        let builder: LLLCommandBuilder
        if let override = builderOverride {
            builder = override
        } else {
            guard let path = Discovery.locateLLL(environment: environment) else {
                return   // lll not installed: hasRefreshed is set by the defer
            }
            builder = LLLCommandBuilder(executable: path, baseEnvironment: environment, home: home)
        }
        lllPath = builder.executable

        let urls = urlsOverride ?? Discovery.serverURLs(environment: environment, home: home)
        let servers = await Discovery.boards(urls: urls, builder: builder)
        self.servers = servers

        // Discovery-order reconcile: server by server (in urls order), teams in the server's order.
        var kept: [Entry] = []
        var keptIDs = Set<String>()
        let answered = Set(servers.filter { $0.failure == nil }.map(\.url))
        for server in servers where server.failure == nil {
            for team in server.teams where !team.archived {
                let board = BoardRef(apiURL: server.url, teamKey: team.key)
                let name = team.name.isEmpty ? team.key : team.name
                if let index = entries.firstIndex(where: { $0.ref.id == board.id }) {
                    var entry = entries[index]
                    entry.name = name
                    kept.append(entry)
                } else {
                    let session = BoardSession(board: board, builder: builder)
                    session.start()
                    kept.append(Entry(ref: board, name: name, session: session))
                }
                keptIDs.insert(board.id)
            }
        }
        // Entries whose server failed this time or is no longer in urls are kept as they are.
        for entry in entries where !answered.contains(entry.ref.apiURL) {
            kept.append(entry)
        }
        // Existing entries that a successful server no longer lists are dropped.
        for entry in entries where answered.contains(entry.ref.apiURL) && !keptIDs.contains(entry.id) {
            entry.session.stop()
        }
        self.entries = kept
    }

    /// Display order: most `waitingForMe` first, then most recent `lastActivity` (nil last), then name.
    /// Task 013: entries whose id is in `config.hiddenBoards` are left out (so is their `totalWaiting`).
    public var sorted: [Entry] {
        entries.sorted { a, b in
            let sa = sidebarSummary(a.session.state)
            let sb = sidebarSummary(b.session.state)
            if sa.waitingForMe != sb.waitingForMe { return sa.waitingForMe > sb.waitingForMe }
            switch (sa.lastActivity, sb.lastActivity) {
            case let (x?, y?):
                if x != y { return x > y }
            case (nil, nil):
                break
            case (nil, _?):
                return false
            case (_?, nil):
                return true
            }
            return a.name < b.name
        }
    }

    /// Sum of `waitingForMe` over all entries (the Dock badge).
    public var totalWaiting: Int {
        entries.reduce(0) { $0 + sidebarSummary($1.session.state).waitingForMe }
    }

    /// `retry()` on every session that is `.needsLogin` or `.offline` (used when the app is re-activated).
    public func retryStalled() {
        for entry in entries {
            switch entry.session.state.connection {
            case .needsLogin, .offline:
                entry.session.retry()
            case .connecting, .live, .reconnecting:
                break
            }
        }
    }

    /// Stops every session (app quit).
    public func stopAll() {
        for entry in entries {
            entry.session.stop()
        }
    }
}
