// Task 026: Workbench rules. One @Test per example row added in row 8 (tasks/026-rules.md).
import Foundation
import Testing
import LLLCore
@testable import LLLClient

@MainActor
@Suite(.timeLimit(.minutes(1)), .serialized) struct RulesWorkbenchTests {
    @Test func row8_firstEvalRecordsStateOnly() async {
        let w = Workbench(environment: [:], home: NSTemporaryDirectory(),
                          builderOverride: Fake.builder(), urlsOverride: ["http://a:1"])
        await w.refresh()
        await waitUntil("both boards live") { w.entries.allSatisfy { $0.session.state.connection == .live } }
        // First evaluation per board: records state, no flood of events at launch.
        #expect(w.evaluateRules(now: Date()) == [])
        // Second call with no change: still nothing.
        #expect(w.evaluateRules(now: Date()) == [])
        w.stopAll()
    }
}
