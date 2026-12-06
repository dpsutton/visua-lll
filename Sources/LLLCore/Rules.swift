import Foundation

// Built-in rules (task 026): five kinds, each with notify/sound/bounce switches.
// Pure: no clock (time comes via `now`), no IO.

/// The five built-in rule kinds. Missing from `RuleSettings.rules` = all off.
public enum RuleKind: String, Codable, CaseIterable, Sendable {
    case waitingForMe
    case waitingOnDirector
    case botClaimEnded
    case stuck
    case connection
}

/// What a rule does: three switches, all off for an absent kind.
public struct RuleSetting: Codable, Equatable, Sendable {
    public var notify: Bool
    public var sound: Bool
    public var bounce: Bool

    public init(notify: Bool = false, sound: Bool = false, bounce: Bool = false) {
        self.notify = notify
        self.sound = sound
        self.bounce = bounce
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        notify = try c.decodeIfPresent(Bool.self, forKey: .notify) ?? false
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? false
        bounce = try c.decodeIfPresent(Bool.self, forKey: .bounce) ?? false
    }

    private enum CodingKeys: String, CodingKey {
        case notify, sound, bounce
    }

    var any: Bool { notify || sound || bounce }
}

/// The rules a person cares about. `rules` holds only the kinds that are on;
/// a missing kind is all off. `stuckAfterHours` is the stuck rule's threshold (0 = off).
public struct RuleSettings: Codable, Equatable, Sendable {
    public var rules: [RuleKind: RuleSetting]
    public var stuckAfterHours: Int

    public init(rules: [RuleKind: RuleSetting] = [:], stuckAfterHours: Int = 24) {
        self.rules = rules
        self.stuckAfterHours = stuckAfterHours
    }

    /// waitingForMe: notify; botClaimEnded: notify; everyone else off; 24 h.
    public static let defaults: RuleSettings = {
        var s = RuleSettings(stuckAfterHours: 24)
        s.rules[.waitingForMe] = RuleSetting(notify: true)
        s.rules[.botClaimEnded] = RuleSetting(notify: true)
        return s
    }()

    /// Lenient: every kind optional, unknown keys ignored.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        stuckAfterHours = try c.decodeIfPresent(Int.self, forKey: .stuckAfterHours) ?? 24
        rules = [:]
        if let s = try c.decodeIfPresent(RuleSetting.self, forKey: .waitingForMe) { rules[.waitingForMe] = s }
        if let s = try c.decodeIfPresent(RuleSetting.self, forKey: .waitingOnDirector) { rules[.waitingOnDirector] = s }
        if let s = try c.decodeIfPresent(RuleSetting.self, forKey: .botClaimEnded) { rules[.botClaimEnded] = s }
        if let s = try c.decodeIfPresent(RuleSetting.self, forKey: .stuck) { rules[.stuck] = s }
        if let s = try c.decodeIfPresent(RuleSetting.self, forKey: .connection) { rules[.connection] = s }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(stuckAfterHours, forKey: .stuckAfterHours)
        for kind in RuleKind.allCases {
            guard let s = rules[kind] else { continue }
            switch kind {
            case .waitingForMe: try c.encode(s, forKey: .waitingForMe)
            case .waitingOnDirector: try c.encode(s, forKey: .waitingOnDirector)
            case .botClaimEnded: try c.encode(s, forKey: .botClaimEnded)
            case .stuck: try c.encode(s, forKey: .stuck)
            case .connection: try c.encode(s, forKey: .connection)
            }
        }
    }

    private enum CodingKeys: String, CodingKey {
        case stuckAfterHours, waitingForMe, waitingOnDirector, botClaimEnded, stuck, connection
    }
}

/// One rule that fired: what to show/play/bounce and what the person should read.
public struct RuleAction: Equatable, Sendable {
    public var title: String
    public var body: String
    public var notify: Bool
    public var sound: Bool
    public var bounce: Bool

    public init(title: String, body: String, notify: Bool, sound: Bool, bounce: Bool) {
        self.title = title
        self.body = body
        self.notify = notify
        self.sound = sound
        self.bounce = bounce
    }
}

/// One action per event, in event order. An event's kind must be in `settings.rules`
/// with at least one switch on, else the event is dropped.
/// A `botClaimEnded` only fires for your own bots.
public func ruleActions(for events: [DerivedEvent], board: String, settings: RuleSettings) -> [RuleAction] {
    var actions: [RuleAction] = []
    for event in events {
        switch event {
        case .startedWaitingForMe(let key, let title):
            guard let s = settings.rules[.waitingForMe], s.any else { continue }
            actions.append(RuleAction(title: board, body: "\(key) is waiting for you: \(title)",
                                      notify: s.notify, sound: s.sound, bounce: s.bounce))
        case .startedWaitingOnDirector(let key, let title):
            guard let s = settings.rules[.waitingOnDirector], s.any else { continue }
            actions.append(RuleAction(title: board, body: "\(key) needs its director: \(title)",
                                      notify: s.notify, sound: s.sound, bounce: s.bounce))
        case .botClaimEnded(let bot, let key, let title, let mine):
            guard mine else { continue }
            guard let s = settings.rules[.botClaimEnded], s.any else { continue }
            actions.append(RuleAction(title: board, body: "\(bot) finished or released \(key): \(title)",
                                      notify: s.notify, sound: s.sound, bounce: s.bounce))
        case .stuck(let key, let title, let state, let hours):
            guard let s = settings.rules[.stuck], s.any else { continue }
            actions.append(RuleAction(title: board, body: "\(key) has been \(state.rawValue) for \(hours) h: \(title)",
                                      notify: s.notify, sound: s.sound, bounce: s.bounce))
        case .connectionChanged(_, let to):
            guard let s = settings.rules[.connection], s.any else { continue }
            let body = (to == .live) ? "Board is live again" : "Board is offline"
            actions.append(RuleAction(title: board, body: body,
                                      notify: s.notify, sound: s.sound, bounce: s.bounce))
        }
    }
    return actions
}
