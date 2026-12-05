import Foundation

public struct Issue: Equatable, Sendable, Decodable {
    public var id: String
    public var key: String
    public var team: String
    public var title: String
    public var description: String
    public var assignee: String
    public var assigneeName: String
    public var creator: String
    public var creatorName: String
    public var project: String
    public var projectName: String
    public var parent: String
    public var emoji: String
    public var refs: String
    public var number: Int
    public var priority: Int
    public var state: IssueState
    public var labels: [String]
    public var labelNames: [String]
    public var blockedBy: [String]
    public var created: Date?
    public var updated: Date?
    public var lastActivity: Date?
    public var claim: Claim?

    public init(id: String, key: String, team: String, title: String,
                description: String, assignee: String, assigneeName: String,
                creator: String, creatorName: String, project: String, projectName: String,
                parent: String, emoji: String, refs: String, number: Int, priority: Int,
                state: IssueState, labels: [String], labelNames: [String], blockedBy: [String],
                created: Date?, updated: Date?, lastActivity: Date?, claim: Claim?) {
        self.id = id
        self.key = key
        self.team = team
        self.title = title
        self.description = description
        self.assignee = assignee
        self.assigneeName = assigneeName
        self.creator = creator
        self.creatorName = creatorName
        self.project = project
        self.projectName = projectName
        self.parent = parent
        self.emoji = emoji
        self.refs = refs
        self.number = number
        self.priority = priority
        self.state = state
        self.labels = labels
        self.labelNames = labelNames
        self.blockedBy = blockedBy
        self.created = created
        self.updated = updated
        self.lastActivity = lastActivity
        self.claim = claim
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        key = c.str(.key)
        team = c.str(.team)
        title = c.str(.title)
        description = c.str(.description)
        assignee = c.str(.assignee)
        assigneeName = c.str(.assigneeName)
        creator = c.str(.creator)
        creatorName = c.str(.creatorName)
        project = c.str(.project)
        projectName = c.str(.projectName)
        parent = c.str(.parent)
        emoji = c.str(.emoji)
        refs = c.str(.refs)
        number = c.int(.number)
        priority = c.int(.priority)
        state = IssueState(rawValue: c.str(.state))
        labels = c.list(.labels)
        labelNames = c.list(.labelNames)
        blockedBy = c.list(.blockedBy)
        created = c.date(.created)
        updated = c.date(.updated)
        lastActivity = c.date(.lastActivity)
        claim = c.opt(.claim)
    }

    private enum CodingKeys: String, CodingKey {
        case id, key, team, title, description, assignee, assigneeName = "assignee_name",
             creator, creatorName = "creator_name", project, projectName = "project_name",
             parent, emoji, refs, number, priority, state, labels,
             labelNames = "label_names", blockedBy = "blocked_by", created, updated,
             lastActivity = "last_activity", claim
    }
}
