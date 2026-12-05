import Foundation

/// The issue state enum. Unknown values are kept, never dropped: the raw
/// string is preserved in `.unknown(_)`.
public enum IssueState: Equatable, Sendable, Decodable {
    case backlog, todo, inProgress, inReview, done, cancelled
    case unknown(String)

    /// Never fails: any string maps to some case.
    public init(rawValue: String) {
        switch rawValue {
        case "backlog": self = .backlog
        case "todo": self = .todo
        case "in-progress": self = .inProgress
        case "in-review": self = .inReview
        case "done": self = .done
        case "cancelled": self = .cancelled
        default: self = .unknown(rawValue)
        }
    }

    public var rawValue: String {
        switch self {
        case .backlog: return "backlog"
        case .todo: return "todo"
        case .inProgress: return "in-progress"
        case .inReview: return "in-review"
        case .done: return "done"
        case .cancelled: return "cancelled"
        case .unknown(let s): return s
        }
    }

    /// False only for done and cancelled.
    public var isOpen: Bool {
        switch self {
        case .done, .cancelled: return false
        default: return true
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = (try? c.decode(String.self)) ?? ""
        self.init(rawValue: s)
    }
}
