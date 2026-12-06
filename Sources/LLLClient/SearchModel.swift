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
    @ObservationIgnored private var generation = 0

    public init(client: BoardClient, debounce: TimeInterval = 0.25) { self.client = client; self.debounce = debounce }

    /// Sets the query. After `debounce` seconds without another change, runs the search. A query that is
    /// empty after trimming clears hits and failure at once and runs nothing. Results of an older query
    /// never replace those of a newer one.
    public func update(query: String) {
        self.query = query
        generation += 1
        let mine = generation
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            hits = []
            failure = nil
            isSearching = false
            return
        }
        isSearching = true
        Task {
            try? await Task.sleep(nanoseconds: UInt64(debounce * 1_000_000_000))
            guard mine == generation else { return }
            let result = await client.search(query)
            guard mine == generation else { return }
            isSearching = false
            switch result {
            case .success(let fresh):
                hits = fresh
                failure = nil
            case .failure(let f):
                hits = []
                failure = f
            }
        }
    }
}
