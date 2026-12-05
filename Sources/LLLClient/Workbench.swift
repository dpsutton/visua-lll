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
        public var id: String { ref.id }
        public init(ref: BoardRef, name: String, session: BoardSession) { self.ref = ref; self.name = name; self.session = session }
    }

    /// In discovery order (server order, then team order). Use `sorted` for display.
    public private(set) var entries: [Entry] = []
    /// What each server answered at the last refresh.
    public private(set) var servers: [ServerBoards] = []
    /// nil until located; stays nil when lll is not installed.
    public private(set) var lllPath: String?
    public private(set) var isRefreshing = false
    public private(set) var hasRefreshed = false

    @ObservationIgnored private let environment: [String: String]
    @ObservationIgnored private let home: String
    @ObservationIgnored private let builderOverride: LLLCommandBuilder?
    @ObservationIgnored private let urlsOverride: [String]?

    /// The two overrides exist for tests: a builder that points at a fake lll, and a fixed server list.
    public init(environment: [String: String], home: String,
                builderOverride: LLLCommandBuilder? = nil, urlsOverride: [String]? = nil) {
        self.environment = environment
        self.home = home
        self.builderOverride = builderOverride
        self.urlsOverride = urlsOverride
    }

    /// Discovers boards and reconciles `entries`: new boards get a started session; boards that a
    /// reachable server no longer lists are stopped and removed; boards of an unreachable server are kept.
    /// Existing sessions are never recreated. Calls made while a refresh is running return at once.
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
