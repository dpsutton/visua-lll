// Task 023 — IssueDetail blocked-by partitioning: open vs finished vs missing refs.
// New file (not an Acceptance* file, which is director-owned).
import Foundation
import Testing
@testable import LLLCore

private func decodeDetail(_ json: String) -> IssueDetail {
    try! LLLJSON.decode(IssueDetail.self, from: Data(json.utf8))
}

@Suite("IssueDetail blocked-by partitioning")
struct IssueDetailBlockedByTests {
    private func detail() -> IssueDetail {
        decodeDetail(#"""
        {
          "id": "i1", "key": "T-1", "number": 1, "state": "todo",
          "blocked_by": ["b-open", "b-done", "b-cancelled", "b-triage", "b-gone"],
          "blocked_by_refs": [
            {"id": "b-open", "key": "T-2", "state": "todo", "title": "Open"},
            {"id": "b-done", "key": "T-3", "state": "done", "title": "Finished"},
            {"id": "b-cancelled", "key": "T-4", "state": "cancelled", "title": "Cancelled"},
            {"id": "b-triage", "key": "T-5", "state": "triage", "title": "Unknown state"}
          ]
        }
        """#)
    }

    @Test func openBlockerKeys() {
        // Unknown states still count as open (`IssueState.isOpen`).
        #expect(detail().openBlockerKeys == ["T-2", "T-5"])
    }

    @Test func finishedBlockerKeys() {
        #expect(detail().finishedBlockerKeys == ["T-3", "T-4"])
    }

    @Test func missingBlockerCount() {
        // "b-gone" is in blocked_by but has no ref: not visible, but still blocks.
        #expect(detail().missingBlockerCount == 1)
    }

    @Test func emptyBlockers() {
        let d = decodeDetail(#"{"id":"i1","key":"T-1","number":1,"state":"todo","blocked_by":[],"blocked_by_refs":[]}"#)
        #expect(d.openBlockerKeys.isEmpty)
        #expect(d.finishedBlockerKeys.isEmpty)
        #expect(d.missingBlockerCount == 0)
    }
}
