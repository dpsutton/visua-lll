import Foundation
import Observation
import LLLCore

// Signatures are director-provided (task 007). Workers: fill in the bodies; do not change
// names, parameters or return types. Private stored properties and private methods may be added.

/// Keeps one board live: a watch child, snapshots, refetches on events, restarts with backoff.
/// Everything here runs on the main actor; `state` is what views observe.
@MainActor
@Observable
public final class BoardSession {
    public let board: BoardRef
    public let client: BoardClient
    public private(set) var state = BoardState()

    @ObservationIgnored private let builder: LLLCommandBuilder
    @ObservationIgnored private let retryDelay: @Sendable (Int) -> TimeInterval
    @ObservationIgnored private let coalesce: TimeInterval

    @ObservationIgnored private var loopTask: Task<Void, Never>?
    @ObservationIgnored private var watch: WatchProcess?
    @ObservationIgnored private var pending = Set<String>()
    @ObservationIgnored private var flushTask: Task<Void, Never>?
    @ObservationIgnored private var flushGeneration = 0
    @ObservationIgnored private var snapshotFailure: Diagnostic?

    /// - retryDelay: seconds to wait before restart number N (default `Backoff.delay`).
    /// - coalesce: how long to collect changed issue keys before refetching them.
    public init(board: BoardRef, builder: LLLCommandBuilder,
                retryDelay: @escaping @Sendable (Int) -> TimeInterval = { Backoff.delay(attempt: $0) },
                coalesce: TimeInterval = 0.15) {
        self.board = board
        self.builder = builder
        self.client = BoardClient(board: board, builder: builder)
        self.retryDelay = retryDelay
        self.coalesce = coalesce
    }

    /// Starts the session. Does nothing if it is already running.
    public func start() {
        if loopTask != nil { return }
        loopTask = Task { await self.runLoop() }
    }

    /// Stops the watch child and all pending work. `state` keeps its last value. Safe to call twice.
    public func stop() {
        loopTask?.cancel()
        loopTask = nil
        flushTask?.cancel()
        flushTask = nil
        watch?.stop()
        watch = nil
        pending.removeAll()
    }

    /// Restart now: used after `.needsLogin`, or to skip a backoff wait. Equivalent to stop() then start().
    public func retry() {
        stop()
        start()
    }

    // MARK: - Loop

    private func apply(_ event: BoardEvent) {
        state = reduce(state, event)
    }

    private func runLoop() async {
        var attempt = 0
        while !Task.isCancelled {
            snapshotFailure = nil
            let passedCursor = state.lastCursor
            let w = WatchProcess(builder.watch(board, after: passedCursor))
            watch = w
            var exit: (code: Int32, diagnostic: Diagnostic?) = (-1, nil)
            var snapshotDone = false          // per round
            var early: Set<String> = []       // keys from events that arrived before this round's snapshot
            for await output in w.start() {
                if Task.isCancelled { break }
                switch output {
                case .status(.ready):
                    // Take the snapshot while the watch is already running. Stdout events that
                    // arrive meanwhile wait in the AsyncStream, so nothing is missed.
                    if await takeSnapshot() {
                        attempt = 0
                        snapshotDone = true
                        apply(.connection(.live))
                        if !early.isEmpty {
                            pending.formUnion(early)
                            early.removeAll()
                            scheduleFlush()
                        }
                    } else {
                        w.stop()   // snapshot failed: end this watch; the exit handling below backs off
                    }
                case .status(.reconnecting), .status(.reconnectFailed):
                    apply(.connection(.reconnecting))
                case .status(.reconnected):
                    apply(.connection(.live))
                case .status:
                    break
                case .event(let event):
                    apply(.activity(event))
                    for effect in plan(event) {
                        switch effect {
                        case .remove(let id):
                            apply(.issueRemoved(id: id))
                        case .refetch(let key):
                            if snapshotDone {
                                pending.insert(key)
                                scheduleFlush()
                            } else {
                                early.insert(key)
                            }
                        }
                    }
                case .undecodable:
                    break
                case .exited(let code, let diagnostic):
                    exit = (code, diagnostic)
                }
            }
            if Task.isCancelled { break }
            // The watch child is gone. Decide what next.
            if exit.code == 6 || exit.diagnostic?.reason == "not_authenticated" {
                apply(.connection(.needsLogin))
                loopTask = nil
                return                      // no automatic retry; retry() starts again
            }
            if passedCursor != nil && (exit.code == 2 || (exit.code == 1 && exit.diagnostic?.reason == "error")) {
                state.lastCursor = nil      // the server refused our cursor: start fresh next time
            }
            if snapshotFailure != nil {
                apply(.connection(.offline(snapshotFailure)))
            } else {
                apply(.connection(.offline(exit.diagnostic)))
            }
            attempt += 1
            try? await Task.sleep(nanoseconds: UInt64(retryDelay(attempt) * 1_000_000_000))
        }
    }

    // MARK: - Snapshot

    private func takeSnapshot() async -> Bool {
        let issues = await client.allIssues()
        if Task.isCancelled { return false }
        switch issues {
        case .failure(let failure):
            snapshotFailure = failure.diagnostic
            return false
        case .success(let issueList):
            let members = await client.members()
            if Task.isCancelled { return false }
            let me = await client.whoami()
            if Task.isCancelled { return false }
            let memberList = (try? members.get()) ?? []
            let identity = try? me.get()
            apply(.snapshot(issues: issueList, members: memberList, me: identity))
            return true
        }
    }

    // MARK: - Refetch coalescing

    private func scheduleFlush() {
        if flushTask != nil { return }
        flushGeneration += 1
        let generation = flushGeneration
        let task = Task {
            try? await Task.sleep(nanoseconds: UInt64(self.coalesce * 1_000_000_000))
            while !Task.isCancelled, !pending.isEmpty {
                let keys = pending
                pending.removeAll()
                if keys.count > 20 {
                    _ = await takeSnapshot()
                    continue
                }
                for key in keys.sorted() {
                    if Task.isCancelled { break }
                    switch await client.issueDetail(key: key) {
                    case .success(let detail?):
                        apply(.issueFetched(detail.issue))
                    case .success(nil):
                        apply(.issueGone(key: key))
                    case .failure:
                        break   // leave it; if the server is down the watch will exit and we resnapshot
                    }
                }
            }
            if flushGeneration == generation {
                flushTask = nil
            }
        }
        flushTask = task
    }
}
