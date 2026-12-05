import Foundation
import Observation
import LLLCore

// Signatures are director-provided (task 012). Workers: fill in the bodies; do not change
// names, parameters or return types. Private stored properties and methods may be added.

/// Loads one issue's detail (comments, docs) on demand for the detail panel.
@MainActor
@Observable
public final class IssueDetailModel {
    public enum Phase: Equatable {
        case idle
        case loading
        case loaded(IssueDetail)
        case gone                      // the issue no longer exists
        case failed(CommandFailure)
    }

    /// The issue key being shown, nil when the panel is closed.
    public private(set) var key: String?
    public private(set) var phase: Phase = .idle
    /// Raw Markdown bodies of docs loaded so far, by slug.
    public private(set) var docBodies: [String: String] = [:]

    @ObservationIgnored private let client: BoardClient
    @ObservationIgnored private var generation = 0

    public init(client: BoardClient) { self.client = client }

    /// Shows another issue (or none). Sets `.loading`, fetches, then sets the outcome. If show() is
    /// called again before the fetch returns, the older result is discarded. Clears `docBodies`.
    public func show(key: String?) async {
        generation += 1
        let mine = generation
        self.key = key
        docBodies = [:]
        guard let key else { phase = .idle; return }
        phase = .loading
        let result = await client.issueDetail(key: key)
        guard mine == generation else { return }
        switch result {
        case .success(let d?): phase = .loaded(d)
        case .success(nil): phase = .gone
        case .failure(let f): phase = .failed(f)
        }
    }

    /// Fetches the current issue again WITHOUT going back to `.loading` (the old content stays visible).
    /// Does nothing when no key is shown.
    public func reload() async {
        guard let key else { return }
        let mine = generation
        let result = await client.issueDetail(key: key)
        guard mine == generation else { return }
        switch result {
        case .success(let d?): phase = .loaded(d)
        case .success(nil): phase = .gone
        case .failure(let f): phase = .failed(f)
        }
    }

    /// Loads a doc body into `docBodies[slug]`. On failure stores nothing.
    public func loadDoc(slug: String) async {
        if case .success(let body) = await client.docBody(slug: slug) {
            docBodies[slug] = body
        }
    }
}
