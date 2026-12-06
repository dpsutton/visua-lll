// Task 026: built-in rules. One @Test per example row in tasks/026-rules.md (rows 1-7).
import Foundation
import Testing
@testable import LLLCore

@Suite struct RulesTests {

    @Test func row1_waitingForMeDefaults() {
        let actions = ruleActions(for: [.startedWaitingForMe(key: "T-1", title: "one")],
                                  board: "VIS", settings: .defaults)
        #expect(actions == [RuleAction(title: "VIS", body: "T-1 is waiting for you: one",
                                       notify: true, sound: false, bounce: false)])
    }

    @Test func row2_waitingOnDirectorOffByDefault() {
        let actions = ruleActions(for: [.startedWaitingOnDirector(key: "T-2", title: "two")],
                                  board: "VIS", settings: .defaults)
        #expect(actions == [])
    }

    @Test func row3_botClaimEndedMineFalse() {
        let settings = RuleSettings(rules: [.botClaimEnded: RuleSetting(notify: true, sound: true, bounce: true)])
        let actions = ruleActions(for: [.botClaimEnded(bot: "bot-a", key: "T-3", title: "three", mine: false)],
                                  board: "VIS", settings: settings)
        #expect(actions == [])
    }

    @Test func row4_botClaimEndedMine() {
        let actions = ruleActions(for: [.botClaimEnded(bot: "bot-a", key: "T-3", title: "three", mine: true)],
                                  board: "VIS", settings: .defaults)
        #expect(actions == [RuleAction(title: "VIS", body: "bot-a finished or released T-3: three",
                                       notify: true, sound: false, bounce: false)])
    }

    @Test func row5_stuckSoundOnly() {
        let settings = RuleSettings(rules: [.stuck: RuleSetting(sound: true)])
        let actions = ruleActions(for: [.stuck(key: "T-6", title: "six", state: .inReview, hours: 25)],
                                  board: "VIS", settings: settings)
        #expect(actions == [RuleAction(title: "VIS", body: "T-6 has been in-review for 25 h: six",
                                       notify: false, sound: true, bounce: false)])
    }

    @Test func row6_connectionOfflineThenLive() {
        let settings = RuleSettings(rules: [.connection: RuleSetting(notify: true)])
        let actions = ruleActions(for: [.connectionChanged(from: .live, to: .offline(nil)),
                                        .connectionChanged(from: .offline(nil), to: .live)],
                                  board: "VIS", settings: settings)
        #expect(actions.map(\.body) == ["Board is offline", "Board is live again"])
        #expect(actions.allSatisfy { $0.notify && !$0.sound && !$0.bounce })
    }

    @Test func row7_configWithoutRulesDecodesDefaults() throws {
        let config = try AppConfig.decode(Data(#"{"folders":[],"boardOrder":[]}"#.utf8))
        #expect(config.rules == .defaults)
        // ... and with a rules key, it round-trips
        let json = try config.encode()
        let decoded = try AppConfig.decode(json)
        #expect(decoded.rules == .defaults)
    }
}
