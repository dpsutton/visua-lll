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
    public func start() { fatalError("task 007") }
    /// Stops the watch child and all pending work. `state` keeps its last value. Safe to call twice.
    public func stop() { fatalError("task 007") }
    /// Restart now: used after `.needsLogin`, or to skip a backoff wait. Equivalent to stop() then start().
    public func retry() { fatalError("task 007") }
}
