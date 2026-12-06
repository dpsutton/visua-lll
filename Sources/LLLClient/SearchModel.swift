import Foundation
import Observation
import LLLCore

// Signatures are director-provided (task 014). Workers: fill in the bodies; private members may be added.

/// ⌘K search over one board through `lll search`.
@MainActor
@Observable
public final class SearchModel {
    public private(set) var query = ""
    public private(set) var hits: [SearchHit] = []
    public private(set) var isSearching = false
    public private(set) var failure: CommandFailure?

    @ObservationIgnored private let client: BoardClient
    @ObservationIgnored private let debounce: TimeInterval

    public init(client: BoardClient, debounce: TimeInterval = 0.25) { self.client = client; self.debounce = debounce }

    /// Sets the query. After `debounce` seconds without another change, runs the search. A query that is
    /// empty after trimming clears hits and failure at once and runs nothing. Results of an older query
    /// never replace those of a newer one.
    public func update(query: String) { fatalError("task 014") }
}
