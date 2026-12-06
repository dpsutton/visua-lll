import Foundation

/// `issue view --json`: one JSON object whose issue is the same issue
/// object everywhere else, plus comments, docs, findings and blocked_by_refs.
public struct IssueDetail: Equatable, Sendable, Decodable {
    public var issue: Issue
    public var comments: [Comment]
    public var docs: [Doc]
    public var findings: [Doc]
    public var blockedByRefs: [IssueRef]

    public init(issue: Issue, comments: [Comment], docs: [Doc], findings: [Doc],
                blockedByRefs: [IssueRef]) {
        self.issue = issue
        self.comments = comments
        self.docs = docs
        self.findings = findings
        self.blockedByRefs = blockedByRefs
    }

    public init(from decoder: Decoder) throws {
        // Decode the issue on the same decoder, then read the extra keys.
        let issue = try Issue(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.issue = issue
        self.comments = c.list(.comments)
        self.docs = c.list(.docs)
        self.findings = c.list(.findings)
        self.blockedByRefs = c.list(.blockedByRefs)
    }

    /// Keys of the issues this issue is blocked by (e.g. ["VIS-14"]).
    /// Convenience for views that render one issue; the graph view reads
    /// GraphModel instead.
    public var blockedKeys: [String] {
        blockedByRefs.map(\.key)
    }

    private enum CodingKeys: String, CodingKey {
        case comments, docs, findings
        case blockedByRefs = "blocked_by_refs"
    }
}
