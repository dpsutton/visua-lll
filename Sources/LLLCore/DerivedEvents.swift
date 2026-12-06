import Foundation

/// The events a board change produces, in terms a person cares about.
/// Pure: no clock (use `now`), no IO.
public enum DerivedEvent: Equatable, Sendable {
    case startedWaitingForMe(key: String, title: String)          // entered waitingForMe(state)
    case startedWaitingOnDirector(key: String, title: String)     // entered waitingOnDirector(state)
    case botClaimEnded(bot: String, key: String, title: String, mine: Bool) // a bot's claim on an issue went away
    case stuck(key: String, title: String, state: IssueState, hours: Int)  // see rule 4
    case connectionChanged(from: Connection, to: Connection)       // only between "live" and anything else
}

/// Compare the board before and after a change and say what happened.
/// Rule order in the result: 1 waiting-for-me, 1 waiting-on-director, 2, 4, 3 (connection last);
/// events within a rule are ordered by issue number (then key).
public func derivedEvents(before: BoardState, after: BoardState, now: Date, stuckAfterHours: Int) -> [DerivedEvent] {
    // Rule 1: startedWaitingForMe, then startedWaitingOnDirector.
    let beforeWaitingMeIDs = Set(waitingForMe(before).map(\.id))
    var waitingMe: [(number: Int, key: String, event: DerivedEvent)] = []
    for issue in waitingForMe(after) where !beforeWaitingMeIDs.contains(issue.id) {
        waitingMe.append((issue.number, issue.key, .startedWaitingForMe(key: issue.key, title: issue.title)))
    }
    waitingMe.sort { $0.number != $1.number ? $0.number < $1.number : $0.key < $1.key }

    let beforeOnDirectorIDs = Set(waitingOnDirector(before).map(\.id))
    var waitingOnDirectorEvents: [(number: Int, key: String, event: DerivedEvent)] = []
    for issue in waitingOnDirector(after) where !beforeOnDirectorIDs.contains(issue.id) {
        waitingOnDirectorEvents.append((issue.number, issue.key, .startedWaitingOnDirector(key: issue.key, title: issue.title)))
    }
    waitingOnDirectorEvents.sort { $0.number != $1.number ? $0.number < $1.number : $0.key < $1.key }

    // Rule 2: a bot's claim on an issue went away.
    var botEvents: [(number: Int, key: String, event: DerivedEvent)] = []
    for issue in before.issues.values {
        guard let claim = issue.claim,
              let member = before.members[claim.member],
              member.kind == "bot" else { continue }
        // Same bot still holds it (or it never went away): no event.
        if after.issues[issue.id]?.claim?.member == claim.member { continue }
        let mine = after.me.map { member.owner == $0.id } ?? false
        botEvents.append((issue.number, issue.key,
                          .botClaimEnded(bot: member.name, key: issue.key, title: issue.title, mine: mine)))
    }
    botEvents.sort { $0.number != $1.number ? $0.number < $1.number : $0.key < $1.key }

    // Rule 4: stuck.
    var stuckEvents: [(number: Int, key: String, event: DerivedEvent)] = []
    if stuckAfterHours > 0 {
        let threshold = Double(stuckAfterHours) * 3600
        for issue in after.issues.values {
            guard issue.state.isOpen, let lastActivity = issue.lastActivity else { continue }
            let elapsed = now.timeIntervalSince(lastActivity)
            guard elapsed > threshold else { continue }
            // Already older than the threshold in before (judged at the same now): already reported.
            if let beforeLast = before.issues[issue.id]?.lastActivity,
               now.timeIntervalSince(beforeLast) > threshold { continue }
            let hours = Int(elapsed / 3600)
            stuckEvents.append((issue.number, issue.key,
                                .stuck(key: issue.key, title: issue.title, state: issue.state, hours: hours)))
        }
        stuckEvents.sort { $0.number != $1.number ? $0.number < $1.number : $0.key < $1.key }
    }

    var events: [DerivedEvent] = waitingMe.map(\.event)
        + waitingOnDirectorEvents.map(\.event)
        + botEvents.map(\.event)
        + stuckEvents.map(\.event)

    // Rule 3: connection changed between "live" and anything else. Last.
    if (before.connection == .live) != (after.connection == .live) {
        events.append(.connectionChanged(from: before.connection, to: after.connection))
    }
    return events
}
