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

    /// Keys of blockers that are still open (`IssueState.isOpen`), in ref order.
    /// A finished blocker is not listed here; it is `finishedBlockerKeys`.
    public var openBlockerKeys: [String] {
        blockedByRefs.filter { $0.state.isOpen }.map(\.key)
    }

    /// Keys of blockers that are done or cancelled, in ref order.
    public var finishedBlockerKeys: [String] {
        blockedByRefs.filter { !$0.state.isOpen }.map(\.key)
    }

    /// Ids in `issue.blockedBy` with no matching ref: not visible on this board,
    /// but still blocking (as `isBlocked` treats a missing blocker).
    public var missingBlockerCount: Int {
        let refIDs = Set(blockedByRefs.map(\.id))
        return issue.blockedBy.filter { !refIDs.contains($0) }.count
    }

    private enum CodingKeys: String, CodingKey {
        case comments, docs, findings
        case blockedByRefs = "blocked_by_refs"
    }
}
