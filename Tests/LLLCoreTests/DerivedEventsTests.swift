// Task 025: derived events tests. One @Test per example row in
// tasks/025-derived-events.md (rows 1-11).
import Foundation
import Testing
@testable import LLLCore

private func decode<T: Decodable>(_ json: String) -> T { try! LLLJSON.decode(T.self, from: Data(json.utf8)) }

private func person(_ id: String, name: String) -> Member {
    decode(#"{"id":"\#(id)","name":"\#(name)","kind":"person","owner":"\#(id)"}"#)
}

private func bot(_ id: String, name: String, owner: String) -> Member {
    decode(#"{"id":"\#(id)","name":"\#(name)","kind":"bot","owner":"\#(owner)"}"#)
}

private func me(_ id: String = "p1", name: String = "dan") -> Identity {
    decode(#"{"id":"\#(id)","name":"\#(name)","kind":"person","server":"http://x","team":"VIS"}"#)
}

private func issue(_ id: String, key: String, _ number: Int, title: String = "",
                   state: String = "todo", creator: String? = nil, assignee: String? = nil,
                   claimMember: String? = nil, claimAgent: String = "",
                   lastActivity: String? = nil, labelNames: [String] = []) -> Issue {
    var json = #"{"id":"\#(id)","key":"\#(key)","number":\#(number),"title":"\#(title)","state":"\#(state)","priority":0"#
    if let creator { json += #","creator":"\#(creator)""# }
    if let assignee { json += #","assignee":"\#(assignee)""# }
    if let claimMember {
        json += #","claim":{"id":"c-\#(id)","member":"\#(claimMember)","holder":"\#(claimMember)","agent":"\#(claimAgent)"}"#
    }
    if let lastActivity { json += #","last_activity":"\#(lastActivity)""# }
    if !labelNames.isEmpty {
        let labels = labelNames.map { #""\#($0)""# }.joined(separator: ",")
        json += #","label_names":[\#(labels)]"#
    }
    json += "}"
    return decode(json)
}

private func board(issues: [Issue], members: [Member], me: Identity? = nil,
                   connection: Connection = .connecting) -> BoardState {
    var s = reduce(BoardState(), .snapshot(issues: issues, members: members, me: me))
    s.connection = connection
    return s
}

private let now: Date = LLLDate.parse("2026-01-02T12:00:00Z")!

@Suite struct DerivedEventsTests {

    @Test func row1_startedWaitingForMe() {
        let members = [person("p1", name: "dan")]
        let before = board(issues: [issue("i1", key: "T-1", 1, title: "one", state: "in-progress", creator: "p1")],
                           members: members, me: me())
        let after = board(issues: [issue("i1", key: "T-1", 1, title: "one", state: "in-review", creator: "p1")],
                          members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24)
                == [.startedWaitingForMe(key: "T-1", title: "one")])
    }

    @Test func row2_alreadyWaitingNoEvent() {
        let members = [person("p1", name: "dan")]
        let before = board(issues: [issue("i1", key: "T-1", 1, title: "before title", state: "in-review", creator: "p1")],
                           members: members, me: me())
        let after = board(issues: [issue("i1", key: "T-1", 1, title: "after title", state: "in-review", creator: "p1")],
                          members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24) == [])
    }

    @Test func row3_startedWaitingOnDirector() {
        let members = [person("p1", name: "dan")]
        let before = board(issues: [issue("i2", key: "T-2", 2, title: "two", state: "todo", creator: "p1")],
                           members: members, me: me())
        let after = board(issues: [issue("i2", key: "T-2", 2, title: "two", state: "todo", creator: "p1",
                                        labelNames: ["needs-director"])],
                          members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24)
                == [.startedWaitingOnDirector(key: "T-2", title: "two")])
    }

    @Test func row4_botClaimEndedMine() {
        let members = [person("p1", name: "dan"), bot("b1", name: "bot-a", owner: "p1")]
        let before = board(issues: [issue("i3", key: "T-3", 3, title: "three", state: "in-progress", claimMember: "b1")],
                           members: members, me: me())
        let after = board(issues: [issue("i3", key: "T-3", 3, title: "three", state: "in-progress")],
                          members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24)
                == [.botClaimEnded(bot: "bot-a", key: "T-3", title: "three", mine: true)])
    }

    @Test func row5_personClaimEndedNotReported() {
        let members = [person("p1", name: "dan"), person("p2", name: "eve")]
        let before = board(issues: [issue("i4", key: "T-4", 4, title: "four", state: "in-progress", claimMember: "p2")],
                           members: members, me: me())
        let after = board(issues: [issue("i4", key: "T-4", 4, title: "four", state: "in-progress")],
                          members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24) == [])
    }

    @Test func row6_deletedIssueStillFires() {
        let members = [person("p1", name: "dan"), bot("b1", name: "bot-a", owner: "p1")]
        let before = board(issues: [issue("i5", key: "T-5", 5, title: "five", state: "in-progress", claimMember: "b1")],
                           members: members, me: me())
        let after = board(issues: [], members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24)
                == [.botClaimEnded(bot: "bot-a", key: "T-5", title: "five", mine: true)])
    }

    @Test func row7_stuck() {
        let members = [person("p1", name: "dan")]
        let before = board(issues: [issue("i6", key: "T-6", 6, title: "six", state: "todo", creator: "p1",
                                          lastActivity: "2026-01-01T13:00:00Z")], members: members, me: me())
        let after = board(issues: [issue("i6", key: "T-6", 6, title: "six", state: "todo", creator: "p1",
                                         lastActivity: "2026-01-01T11:00:00Z")], members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24)
                == [.stuck(key: "T-6", title: "six", state: .todo, hours: 25)])
    }

    @Test func row8_alreadyStaleNoEvent() {
        let members = [person("p1", name: "dan")]
        let before = board(issues: [issue("i6", key: "T-6", 6, title: "six", state: "todo", creator: "p1",
                                          lastActivity: "2026-01-01T11:00:00Z")], members: members, me: me())
        let after = board(issues: [issue("i6", key: "T-6", 6, title: "six", state: "todo", creator: "p1",
                                         lastActivity: "2026-01-01T11:00:00Z")], members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24) == [])
    }

    @Test func row9_stuckRuleOff() {
        let members = [person("p1", name: "dan")]
        let before = board(issues: [issue("i6", key: "T-6", 6, title: "six", state: "todo", creator: "p1",
                                          lastActivity: "2026-01-01T13:00:00Z")], members: members, me: me())
        let after = board(issues: [issue("i6", key: "T-6", 6, title: "six", state: "todo", creator: "p1",
                                         lastActivity: "2026-01-01T11:00:00Z")], members: members, me: me())
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 0) == [])
    }

    @Test func row10_connectionChanged() {
        let members = [person("p1", name: "dan")]
        let before = board(issues: [], members: members, me: me(), connection: .live)
        let after = board(issues: [], members: members, me: me(), connection: .offline(nil))
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24)
                == [.connectionChanged(from: .live, to: .offline(nil))])

        let before2 = board(issues: [], members: members, me: me(), connection: .offline(nil))
        let after2 = board(issues: [], members: members, me: me(), connection: .reconnecting)
        #expect(derivedEvents(before: before2, after: after2, now: now, stuckAfterHours: 24) == [])
    }

    @Test func row11_mixedRuleOrder() {
        let members = [person("p1", name: "dan"), bot("b1", name: "bot-a", owner: "p1")]
        let before = board(issues: [issue("i1", key: "T-1", 1, title: "one", state: "in-progress", creator: "p1"),
                                    issue("i3", key: "T-3", 3, title: "three", state: "in-progress", claimMember: "b1")],
                           members: members, me: me(), connection: .live)
        let after = board(issues: [issue("i1", key: "T-1", 1, title: "one", state: "in-review", creator: "p1"),
                                   issue("i3", key: "T-3", 3, title: "three", state: "in-progress")],
                          members: members, me: me(), connection: .offline(nil))
        #expect(derivedEvents(before: before, after: after, now: now, stuckAfterHours: 24)
                == [.startedWaitingForMe(key: "T-1", title: "one"),
                   .botClaimEnded(bot: "bot-a", key: "T-3", title: "three", mine: true),
                   .connectionChanged(from: .live, to: .offline(nil))])
    }
}
