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

public func columns(_ state: BoardState) -> [BoardColumn] { fatalError("task 005") }
public func myBotIDs(_ state: BoardState) -> Set<String> { fatalError("task 005") }
public func waitingForMe(_ state: BoardState) -> [Issue] { fatalError("task 005") }
public func activeBots(_ state: BoardState) -> [BotActivity] { fatalError("task 005") }
public func attention(_ state: BoardState) -> Attention { fatalError("task 005") }
public func sidebarSummary(_ state: BoardState) -> SidebarSummary { fatalError("task 005") }
public func children(of issueID: String, in state: BoardState) -> [Issue] { fatalError("task 005") }
public func isBlocked(_ issue: Issue, in state: BoardState) -> Bool { fatalError("task 005") }
