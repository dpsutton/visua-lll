import Foundation

public struct Claim: Equatable, Sendable, Decodable {
    public var id: String
    public var member: String
    public var holder: String
    public var agent: String
    public var claimed: Date?
    public var renewed: Date?

    public init(id: String, member: String, holder: String, agent: String,
                claimed: Date?, renewed: Date?) {
        self.id = id
        self.member = member
        self.holder = holder
        self.agent = agent
        self.claimed = claimed
        self.renewed = renewed
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.str(.id)
        member = c.str(.member)
        holder = c.str(.holder)
        agent = c.str(.agent)
        claimed = c.date(.claimed)
        renewed = c.date(.renewed)
    }

    private enum CodingKeys: String, CodingKey {
        case id, member, holder, agent, claimed, renewed
    }
}
