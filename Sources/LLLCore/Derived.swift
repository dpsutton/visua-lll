import Foundation

// Signatures are director-provided (task 005). Workers: fill in the bodies; do not change
// names, parameters or return types. Rules: docs/DECISIONS.md D5 and D6, and the task file.

/// One column of the board view.
public struct BoardColumn: Equatable, Sendable {
    public var state: IssueState
    public var issues: [Issue]
    public init(state: IssueState, issues: [Issue]) { self.state = state; self.issues = issues }
}

/// A bot that holds a claim right now.
public struct BotActivity: Equatable, Sendable {
    public var memberID: String
    public var name: String
    public var agent: String
    public var issueKey: String
    public var issueTitle: String
    public var mine: Bool
    public init(memberID: String, name: String, agent: String, issueKey: String, issueTitle: String, mine: Bool) {
        self.memberID = memberID; self.name = name; self.agent = agent
        self.issueKey = issueKey; self.issueTitle = issueTitle; self.mine = mine
    }
}

/// What one sidebar row shows.
public struct SidebarSummary: Equatable, Sendable {
    public var inProgress: Int
    public var inReview: Int
    public var waitingForMe: Int
    public var activeBots: [String]
    public var lastActivity: Date?
    public init(inProgress: Int, inReview: Int, waitingForMe: Int, activeBots: [String], lastActivity: Date?) {
        self.inProgress = inProgress; self.inReview = inReview; self.waitingForMe = waitingForMe
        self.activeBots = activeBots; self.lastActivity = lastActivity
    }
}

/// The attention view.
public struct Attention: Equatable, Sendable {
    public var waiting: [Issue]
    public var mine: [Issue]
    public var bots: [BotActivity]
    public init(waiting: [Issue], mine: [Issue], bots: [BotActivity]) {
        self.waiting = waiting; self.mine = mine; self.bots = bots
    }
}

/// Sort ranks: 1, 2, 3, 4 come first in that order, then 0 (none) last.

private func priorityRank(_ priority: Int) -> Int {
    switch priority {
    case 1: return 0
    case 2: return 1
    case 3: return 2
    case 4: return 3
    default: return 4
    }
}


private func byRankThenNumber(_ x: Issue, _ y: Issue) -> Bool {
    let r = priorityRank(x.priority)
    let s = priorityRank(y.priority)
    if r != s { return r < s }
    return x.number < y.number
}


public func columns(_ state: BoardState) -> [BoardColumn] {
    let order: [(state: IssueState, matches: (Issue) -> Bool)] = [
        (.backlog, { issue in
            switch issue.state {
            case .backlog: return true
            case .unknown: return true
            default: return false
            }
        }),
        (.todo, { $0.state == .todo }),
        (.inProgress, { $0.state == .inProgress }),
        (.inReview, { $0.state == .inReview }),
        (.done, { $0.state == .done }),
    ]
    return order.map { target, predicate in
        let issues = state.issues.values.filter { issue in
            if case .cancelled = issue.state { return false }
            return predicate(issue)
        }.sorted(by: byRankThenNumber)
        return BoardColumn(state: target, issues: issues)
    }
}

public func myBotIDs(_ state: BoardState) -> Set<String> {
    guard let me = state.me else { return [] }
    return Set(state.members.values.filter { $0.kind == "bot" && $0.owner == me.id }.map(\.id))
}

private func waitingSort(_ a: Issue, _ b: Issue) -> Bool {
    switch (a.lastActivity, b.lastActivity) {
    case (nil, nil):
        return a.number < b.number
    case (nil, _):
        return false
    case (_, nil):
        return true
    default:
        let l = a.lastActivity!
        let r = b.lastActivity!
        if l != r { return l > r }
        return a.number < b.number
    }
}


public func waitingForMe(_ state: BoardState) -> [Issue] {
    guard let me = state.me else { return [] }
    let ids = Set([me.id] + myBotIDs(state))
    let waiting = state.issues.values.filter { issue in
        guard issue.state == .inReview else { return false }
        if ids.contains(issue.creator) { return true }
        if ids.contains(issue.assignee) { return true }
        if let member = issue.claim?.member, ids.contains(member) { return true }
        return false
    }
    return waiting.sorted(by: waitingSort)
}

public func activeBots(_ state: BoardState) -> [BotActivity] {
    struct Entry {
        let activity: BotActivity
        let number: Int
    }
    var entries: [Entry] = []
    for issue in state.issues.values {
        guard let claim = issue.claim,
              let member = state.members[claim.member],
              member.kind == "bot" else { continue }
        let mine = state.me.map { member.owner == $0.id } ?? false
        entries.append(Entry(activity: BotActivity(memberID: member.id, name: member.name, agent: claim.agent, issueKey: issue.key, issueTitle: issue.title, mine: mine), number: issue.number))
    }
    entries.sort { a, b in
        if a.activity.name != b.activity.name { return a.activity.name < b.activity.name }
        return a.number < b.number
    }
    return entries.map(\.activity)
}

public func attention(_ state: BoardState) -> Attention {
    let waiting = waitingForMe(state)
    let waitingIDs = Set(waiting.map(\.id))
    let bots = activeBots(state)
    let mine: [Issue]
    if let me = state.me {
        mine = state.issues.values.filter { issue in
            guard issue.state.isOpen else { return false }
            if waitingIDs.contains(issue.id) { return false }
            return issue.assignee == me.id || issue.claim?.member == me.id
        }.sorted(by: byRankThenNumber)
    } else {
        mine = []
    }
    return Attention(waiting: waiting, mine: mine, bots: bots)
}

public func sidebarSummary(_ state: BoardState) -> SidebarSummary {
    let waiting = waitingForMe(state)
    let bots = activeBots(state)
    let distinctNames = Set(bots.map(\.name))
    return SidebarSummary(
        inProgress: state.issues.values.filter { $0.state == .inProgress }.count,
        inReview: state.issues.values.filter { $0.state == .inReview }.count,
        waitingForMe: waiting.count,
        activeBots: distinctNames.sorted(),
        lastActivity: state.issues.values.compactMap(\.lastActivity).max()
    )
}

public func children(of issueID: String, in state: BoardState) -> [Issue] {
    state.issues.values.filter { $0.parent == issueID }.sorted { $0.number < $1.number }
}

public func isBlocked(_ issue: Issue, in state: BoardState) -> Bool {
    for id in issue.blockedBy {
        guard let blocker = state.issues[id] else { return true }
        if blocker.state.isOpen { return true }
    }
    return false
}
