// Task 027: hooks. One @Test per example row in tasks/027-hooks.md (rows 1-10).
import Foundation
import Testing
@testable import LLLCore

private func watchEvent(seq: Int, cursor: String, topic: String = "issues",
                        action: String = "update", key: String = "T-1",
                        authorName: String = "Dan",
                        created: Date? = nil,
                        changes: [String: Change] = [:],
                        recordID: String? = nil) -> WatchEvent {
    WatchEvent(cursor: cursor, topic: topic, action: action, key: key,
               author: "u1", authorName: authorName, authorKind: "person",
               agent: "", seq: seq, created: created, changes: changes, recordID: recordID)
}

private func state(_ events: [WatchEvent]) -> BoardState {
    var s = BoardState()
    s.activity = events
    return s
}

private func dec(_ line: String) -> JSONValue {
    try! LLLJSON.decode(JSONValue.self, from: Data(line.utf8))
}

private func object(_ v: JSONValue?) -> [String: JSONValue] {
    guard case .object(let obj)? = v else { return [:] }
    return obj
}

@Suite struct HooksTests {

    @Test func row1_newWatchEventsOldestFirst() {
        // before.activity = [e2, e1] (seq 2, 1, cursors "c2", "c1"); after.activity = [e4, e3, e2, e1]
        let before = state([watchEvent(seq: 2, cursor: "c2"), watchEvent(seq: 1, cursor: "c1")])
        let after = state([watchEvent(seq: 4, cursor: "c4"), watchEvent(seq: 3, cursor: "c3"),
                           watchEvent(seq: 2, cursor: "c2"), watchEvent(seq: 1, cursor: "c1")])
        #expect(newWatchEvents(before: before, after: after) == [watchEvent(seq: 3, cursor: "c3"),
                                                                  watchEvent(seq: 4, cursor: "c4")])
    }

    @Test func row2_noNewEvents() {
        let before = state([watchEvent(seq: 2, cursor: "c2"), watchEvent(seq: 1, cursor: "c1")])
        #expect(newWatchEvents(before: before, after: before) == [])
        #expect(newWatchEvents(before: before, after: state([])) == [])
    }

    @Test func row3_derivedEnvelopeLine() {
        let envelope = HookEnvelope(board: "http://a:1#VIS", team: "VIS", name: "VIS",
                                   payload: .derived(.startedWaitingForMe(key: "T-1", title: "one")))
        #expect(envelope.encodedLine() == "{\"board\":\"http://a:1#VIS\",\"event\":{\"key\":\"T-1\",\"title\":\"one\",\"type\":\"startedWaitingForMe\"},\"kind\":\"derived\",\"name\":\"VIS\",\"team\":\"VIS\",\"v\":1}")
    }

    @Test func row4_watchEnvelopeDecodes() {
        let event = watchEvent(seq: 3, cursor: "c3", topic: "issues", action: "update", key: "T-1",
                              authorName: "Dan", created: LLLDate.parse("2026-01-02T12:00:00Z"),
                              changes: ["state": Change(from: .string("todo"), to: .string("in-progress"))])
        let envelope = HookEnvelope(board: "http://a:1#VIS", team: "VIS", name: "VIS", payload: .watch(event))
        let decoded = object(dec(envelope.encodedLine()))
        #expect(decoded["kind"] == .string("watch"))
        let eventObj = object(decoded["event"])
        #expect(eventObj["cursor"] == .string("c3"))
        #expect(eventObj["author_name"] == .string("Dan"))
        #expect(eventObj["seq"] == .number(3))
        #expect(eventObj["created"] == .string("2026-01-02T12:00:00.000Z"))
        let changes = object(eventObj["changes"])
        let stateObj = object(changes["state"])
        #expect(stateObj["to"] == .string("in-progress"))
        #expect(eventObj["record_id"] == .null)
    }

    @Test func row5_threeDerivedEnvelopes() {
        let botClaim = HookEnvelope(board: "b", team: "t", name: "n",
                                   payload: .derived(.botClaimEnded(bot: "bot-a", key: "T-3", title: "t", mine: true)))
        let stuck = HookEnvelope(board: "b", team: "t", name: "n",
                                 payload: .derived(.stuck(key: "T-6", title: "t", state: .inReview, hours: 25)))
        let conn = HookEnvelope(board: "b", team: "t", name: "n",
                                payload: .derived(.connectionChanged(from: .live, to: .offline(nil))))

        let botObj = object(object(dec(botClaim.encodedLine()))["event"])
        #expect(botObj["type"] == .string("botClaimEnded"))
        #expect(botObj["bot"] == .string("bot-a"))
        #expect(botObj["mine"] == .bool(true))

        let stuckObj = object(object(dec(stuck.encodedLine()))["event"])
        #expect(stuckObj["type"] == .string("stuck"))
        #expect(stuckObj["state"] == .string("in-review"))
        #expect(stuckObj["hours"] == .number(25))

        let connObj = object(object(dec(conn.encodedLine()))["event"])
        #expect(connObj["type"] == .string("connectionChanged"))
        #expect(connObj["from"] == .string("live"))
        #expect(connObj["to"] == .string("offline"))
    }

    @Test func row6_envelopesOrderedWatchThenDerived() {
        let before = state([watchEvent(seq: 2, cursor: "c2"), watchEvent(seq: 1, cursor: "c1")])
        let after = state([watchEvent(seq: 4, cursor: "c4"), watchEvent(seq: 3, cursor: "c3"),
                           watchEvent(seq: 2, cursor: "c2"), watchEvent(seq: 1, cursor: "c1")])
        let derived: [DerivedEvent] = [.startedWaitingForMe(key: "T-1", title: "one")]
        let envelopes = hookEnvelopes(board: "http://a:1#VIS", team: "VIS", name: "VIS",
                                      before: before, after: after, derived: derived)
        #expect(envelopes.count == 3)
        #expect(envelopes.map(\.kind) == ["watch", "watch", "derived"])
        #expect(envelopes.allSatisfy { $0.board == "http://a:1#VIS" })
        #expect(envelopes[0].payload == .watch(watchEvent(seq: 3, cursor: "c3")))
        #expect(envelopes[1].payload == .watch(watchEvent(seq: 4, cursor: "c4")))
        #expect(envelopes[2].payload == .derived(.startedWaitingForMe(key: "T-1", title: "one")))
    }

    @Test func row7_notifyWithBody() {
        let actions = parseHookOutput("{\"notify\":true,\"body\":\"hi\"}\n", board: "VIS")
        #expect(actions == [RuleAction(title: "VIS", body: "hi", notify: true, sound: false, bounce: false)])
    }

    @Test func row8_titleAndTwoFlags() {
        let actions = parseHookOutput("{\"title\":\"Deploy\",\"body\":\"done\",\"sound\":true,\"bounce\":true}\n", board: "VIS")
        #expect(actions == [RuleAction(title: "Deploy", body: "done", notify: false, sound: true, bounce: true)])
    }

    @Test func row9_ignoredLinesProduceNothing() {
        let actions = parseHookOutput("starting\n{\"log\":\"x\"}\n{\"notify\":false}\n\n[1,2]\n", board: "VIS")
        #expect(actions == [])
    }

    @Test func row10_twoActionsInOrder() {
        let actions = parseHookOutput("{\"notify\":true,\"body\":\"a\"}\n\n  {\"sound\":true,\"body\":\"b\"}  \n", board: "VIS")
        #expect(actions.map(\.body) == ["a", "b"])
        #expect(actions.map(\.notify) == [true, false])
        #expect(actions.map(\.sound) == [false, true])
    }
}
