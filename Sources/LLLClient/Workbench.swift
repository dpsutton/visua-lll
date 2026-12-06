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
    /// Task 027: the hooks runner; executables in `store.hooksDirectory`.
    public let hooks: HookRunner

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
        let s = store ?? AppConfigStore(directory: AppConfigStore.defaultDirectory(environment: environment, home: home))
        self.store = s
        self.config = s.load()
        self.hooks = HookRunner(directory: s.hooksDirectory, environment: environment)
    }

    // MARK: - Task 013: onboarding

    /// `FolderBoards.resolve`; on success stores an `AppConfig.Folder` (replacing one with the same path),
    /// saves, refreshes, and returns the board (so the view can select it). The failure is returned as is.
    public func addFolder(_ path: String) async -> Result<BoardRef, FolderBoardFailure> {
        await waitForRefresh()
        switch await FolderBoards.resolve(folder: path, builder: defaultBuilder()) {
        case .failure(let failure):
            return .failure(failure)
        case .success(let ref):
            let next = config.adding(folder: AppConfig.Folder(path: path, apiURL: ref.apiURL, teamKey: ref.teamKey))
            if next != config {
                try? store.save(next)
                config = next
            }
            await refresh()
            return .success(ref)
        }
    }

    /// Removes the folder from `config`, saves, refreshes (entries of a URL nobody lists any more are stopped and dropped).
    public func removeFolder(_ path: String) async {
        await waitForRefresh()
        let next = config.removing(folderPath: path)
        if next != config {
            try? store.save(next)
            config = next
        }
        await refresh()
    }

    /// `AppConfig.normalizeServerURL`; nil -> `CommandFailure(exitCode: 2, diagnostic: nil)` without running anything.
    /// The server is the existing one with that URL, else a new one (id: 8 lowercase hex characters of a UUID).
    /// `ServerLogin.login` into `store.configHome(for:)`; on failure nothing is stored (a new folder is removed
    /// again) and the failure is returned; on success the server is stored, saved, and `refresh()` runs. nil = success.
    public func addServer(url: String, token: String) async -> CommandFailure? {
        await waitForRefresh()
        guard let normalized = AppConfig.normalizeServerURL(url) else {
            return CommandFailure(exitCode: 2, diagnostic: nil)
        }
        let existing = config.servers.first(where: { $0.url == normalized })
        let isNew = existing == nil
        let server = existing ?? AppConfig.RemoteServer(id: String(UUID().uuidString.lowercased().prefix(8)), url: normalized)
        let failure = await ServerLogin.login(url: normalized, token: token,
                                              configHome: store.configHome(for: server),
                                              builder: defaultBuilder())
        if let failure {
            if isNew {
                try? store.removeFiles(of: server)
            }
            return failure
        }
        let next = config.adding(server: server)
        try? store.save(next)
        config = next
        await refresh()
        return nil
    }

    /// Stops and drops the server's entries, removes it from `config`, deletes its files, saves.
    public func removeServer(id: String) async {
        await waitForRefresh()
        let server = config.servers.first(where: { $0.id == id })
        let next = config.removing(serverID: id)
        if next != config {
            try? store.save(next)
            config = next
        }
        for entry in entries where entry.serverID == id {
            entry.session.stop()
        }
        entries = entries.filter { $0.serverID != id }
        if let server {
            try? store.removeFiles(of: server)
        }
        await refresh()
    }

    /// `config.hiding(_:)` / `unhiding(_:)`, then save. Sessions keep running (cheap, and unhide is instant).
    public func hide(boardID: String) {
        let next = config.hiding(boardID)
        if next != config {
            try? store.save(next)
            config = next
        }
    }

    public func unhide(boardID: String) {
        let next = config.unhiding(boardID)
        if next != config {
            try? store.save(next)
            config = next
        }
    }

    /// The hidden entries, in `entries` order (for an "unhide" list).
    public var hidden: [Entry] {
        entries.filter { config.hiddenBoards.contains($0.id) }
    }

    // MARK: - Refresh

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
        hooks.rescan()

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

        // Folders: re-resolve each; keep stored values on failure; update and save on change.
        var nextConfig = config
        var folderURLs: [String] = []
        var folderChanged = false
        for folder in config.folders {
            switch await FolderBoards.resolve(folder: folder.path, builder: builder) {
            case .failure:
                folderURLs.append(folder.apiURL)
            case .success(let ref):
                if folder.apiURL != ref.apiURL || folder.teamKey != ref.teamKey {
                    nextConfig = nextConfig.adding(folder: AppConfig.Folder(path: folder.path, apiURL: ref.apiURL, teamKey: ref.teamKey))
                    folderChanged = true
                }
                folderURLs.append(ref.apiURL)
            }
        }
        if folderChanged {
            try? store.save(nextConfig)
            config = nextConfig
        }

        // The server list: default (own login + folders) first, then remotes.
        let urls = urlsOverride ?? Discovery.serverURLs(environment: environment, home: home)
        var defaultURLs = Array(urls)
        for url in folderURLs where !defaultURLs.contains(url) {
            defaultURLs.append(url)
        }

        var remoteBuilders: [(server: AppConfig.RemoteServer, builder: LLLCommandBuilder)] = []
        for server in config.servers {
            remoteBuilders.append((server, builder.with(configHome: store.configHome(for: server))))
        }

        var allServers: [ServerBoards] = []
        if !defaultURLs.isEmpty {
            allServers.append(contentsOf: await Discovery.boards(urls: defaultURLs, builder: builder))
        }
        for (server, remoteBuilder) in remoteBuilders {
            allServers.append(contentsOf: await Discovery.boards(urls: [server.url], builder: remoteBuilder))
        }
        self.servers = allServers

        // Reconcile.
        var kept: [Entry] = []
        var keptIDs = Set<String>()
        var urlToServerID: [String: String?] = [:]
        var urlToBuilder: [String: LLLCommandBuilder] = [:]
        for url in defaultURLs {
            urlToServerID[url] = nil
            urlToBuilder[url] = builder
        }
        for (server, remoteBuilder) in remoteBuilders {
            urlToServerID[server.url] = server.id
            urlToBuilder[server.url] = remoteBuilder
        }

        let answeredURLs = Set(allServers.map(\.url))
        for server in allServers where server.failure == nil {
            for team in server.teams where !team.archived {
                let board = BoardRef(apiURL: server.url, teamKey: team.key)
                let name = team.name.isEmpty ? team.key : team.name
                let sid = urlToServerID[server.url] ?? nil
                if let index = self.entries.firstIndex(where: { $0.ref.id == board.id }) {
                    var entry = self.entries[index]
                    entry.name = name
                    kept.append(entry)
                } else {
                    let b = urlToBuilder[server.url] ?? builder
                    let session = BoardSession(board: board, builder: b)
                    session.start()
                    kept.append(Entry(ref: board, name: name, session: session, serverID: sid))
                }
                keptIDs.insert(board.id)
            }
        }
        for entry in self.entries where !keptIDs.contains(entry.id) {
            if answeredURLs.contains(entry.ref.apiURL) {
                if let failure = allServers.first(where: { $0.url == entry.ref.apiURL })?.failure {
                    _ = failure
                    kept.append(entry)
                } else {
                    entry.session.stop()
                }
            } else {
                entry.session.stop()
            }
        }
        self.entries = kept
    }

    /// Display order: the automatic order (most `waitingForMe` first, then most recent `lastActivity`
    /// (nil last), then name) passed through `orderBoards` so a stored manual order wins.
    public var sorted: [Entry] {
        let automatic = entries.filter { !config.hiddenBoards.contains($0.id) }.sorted { a, b in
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
        let order = orderBoards(automatic: automatic.map(\.id), manual: config.boardOrder)
        let byID = Dictionary(uniqueKeysWithValues: automatic.map { ($0.id, $0) })
        return order.compactMap { byID[$0] }
    }

    /// Moves `boardID` `step` places (-1 up, +1 down) in the visible order, storing the result as the
    /// manual order and saving it the same way task 013 saves config. No-op when the board is hidden or
    /// the move would leave the order unchanged.
    public func move(boardID: String, by step: Int) {
        let current = sorted.map(\.id)
        let next = moving(boardID, by: step, in: current)
        guard next != current else { return }
        var nextConfig = config
        nextConfig.boardOrder = next
        try? store.save(nextConfig)
        config = nextConfig
    }

    /// Clears the manual order and saves (display falls back to the automatic order).
    public func resetOrder() {
        guard !config.boardOrder.isEmpty else { return }
        var nextConfig = config
        nextConfig.boardOrder = []
        try? store.save(nextConfig)
        config = nextConfig
    }

    /// Sum of `waitingForMe` over all entries (the Dock badge).
    public var totalWaiting: Int {
        entries.filter { !config.hiddenBoards.contains($0.id) }.reduce(0) { $0 + sidebarSummary($1.session.state).waitingForMe }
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

    // MARK: - Rules (task 026)

    /// The last state each board was evaluated against. First evaluation per board only
    /// records it (no flood of events at launch).
    @ObservationIgnored private var lastStates: [String: BoardState] = [:]

    /// Compare each entry's last seen state with its current one and return the actions.
    /// Entries that vanished are forgotten so a returned board starts fresh.
    public func evaluateRules(now: Date) -> [RuleAction] {
        let ids = Set(entries.map(\.id))
        lastStates = lastStates.filter { ids.contains($0.key) }
        var actions: [RuleAction] = []
        for entry in entries {
            let current = entry.session.state
            if let before = lastStates[entry.id] {
                let events = derivedEvents(before: before, after: current, now: now,
                                            stuckAfterHours: config.rules.stuckAfterHours)
                actions.append(contentsOf: ruleActions(for: events, board: entry.name, settings: config.rules))
                if hooks.isActive {
                    hooks.dispatch(hookEnvelopes(board: entry.id, team: entry.ref.teamKey, name: entry.name,
                                                 before: before, after: current, derived: events))
                }
            }
            lastStates[entry.id] = current
        }
        return actions
    }

    /// Saves the rules like other config (defaults on an old config; an unchanged set is a no-op).
    public func setRules(_ rules: RuleSettings) {
        guard rules != config.rules else { return }
        var next = config
        next.rules = rules
        try? store.save(next)
        config = next
    }

    /// Yields once a minute while the stuck rule is on (any switch). Task.sleep; no Timer.
    public func ruleTicks() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 60_000_000_000)
                    let stuck = config.rules.rules[.stuck]
                    if let stuck, stuck.notify || stuck.sound || stuck.bounce {
                        continuation.yield()
                    }
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Stops every session (app quit).
    public func stopAll() {
        for entry in entries {
            entry.session.stop()
        }
    }

    // MARK: - private

    private func defaultBuilder() -> LLLCommandBuilder {
        if let override = builderOverride { return override }
        if let path = Discovery.locateLLL(environment: environment) {
            return LLLCommandBuilder(executable: path, baseEnvironment: environment, home: home)
        }
        return LLLCommandBuilder(executable: "lll", baseEnvironment: environment, home: home)
    }

    private func waitForRefresh() async {
        while isRefreshing {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }
}
