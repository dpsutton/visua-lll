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
    public func refresh() async { fatalError("task 010") }

    /// Display order: most `waitingForMe` first, then most recent `lastActivity` (nil last), then name.
    public var sorted: [Entry] { fatalError("task 010") }

    /// Sum of `waitingForMe` over all entries (the Dock badge).
    public var totalWaiting: Int { fatalError("task 010") }

    /// `retry()` on every session that is `.needsLogin` or `.offline` (used when the app is re-activated).
    public func retryStalled() { fatalError("task 010") }

    /// Stops every session (app quit).
    public func stopAll() { fatalError("task 010") }
}
