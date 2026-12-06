import Foundation

/// The envelope a hook reads on stdin: one JSON object per board event, then end of input.
/// Pure: no IO. Dates are written with ISO8601DateFormatter using
/// [.withInternetDateTime, .withFractionalSeconds]; nil dates become JSON null.
public struct HookEnvelope: Equatable, Sendable {
    public enum Payload: Equatable, Sendable {
        case watch(WatchEvent)
        case derived(DerivedEvent)
    }
    public var board: String      // BoardRef.id, e.g. "http://a:1#VIS"
    public var team: String       // BoardRef.teamKey
    public var name: String       // the board's display name (Workbench.Entry.name)
    public var payload: Payload

    public init(board: String, team: String, name: String, payload: Payload) {
        self.board = board
        self.team = team
        self.name = name
        self.payload = payload
    }

    public var kind: String {
        switch payload {
        case .watch: return "watch"
        case .derived: return "derived"
        }
    }

    /// One line of JSON (no newline inside), keys sorted.
    public func encodedLine() -> String {
        let event: JSONValue
        switch payload {
        case .watch(let e):
            event = Hooks.watchEventValue(e)
        case .derived(let e):
            event = Hooks.derivedEventValue(e)
        }
        let value = JSONValue.object([
            "v": .number(1),
            "board": .string(board),
            "team": .string(team),
            "name": .string(name),
            "kind": .string(kind),
            "event": event,
        ])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        // JSONValue is always encodable; the catch is unreachable.
        guard let data = try? encoder.encode(value) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

private enum Hooks {
    static let dateFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static func formatDate(_ date: Date) -> String {
        dateFormatter.string(from: date)
    }

    static func connectionName(_ connection: Connection) -> String {
        switch connection {
        case .connecting: return "connecting"
        case .live: return "live"
        case .reconnecting: return "reconnecting"
        case .offline: return "offline"
        case .needsLogin: return "needsLogin"
        }
    }

    static func watchEventValue(_ event: WatchEvent) -> JSONValue {
        .object([
            "cursor": .string(event.cursor),
            "topic": .string(event.topic),
            "action": .string(event.action),
            "key": .string(event.key),
            "author": .string(event.author),
            "author_name": .string(event.authorName),
            "author_kind": .string(event.authorKind),
            "agent": .string(event.agent),
            "seq": .number(Double(event.seq)),
            "created": event.created.map { .string(formatDate($0)) } ?? .null,
            "changes": .object(event.changes.mapValues { changeValue($0) }),
            "record_id": event.recordID.map { .string($0) } ?? .null,
        ])
    }

    static func changeValue(_ change: Change) -> JSONValue {
        .object(["from": change.from, "to": change.to])
    }

    static func derivedEventValue(_ event: DerivedEvent) -> JSONValue {
        switch event {
        case .startedWaitingForMe(let key, let title):
            return .object([
                "type": .string("startedWaitingForMe"),
                "key": .string(key),
                "title": .string(title),
            ])
        case .startedWaitingOnDirector(let key, let title):
            return .object([
                "type": .string("startedWaitingOnDirector"),
                "key": .string(key),
                "title": .string(title),
            ])
        case .botClaimEnded(let bot, let key, let title, let mine):
            return .object([
                "type": .string("botClaimEnded"),
                "bot": .string(bot),
                "key": .string(key),
                "title": .string(title),
                "mine": .bool(mine),
            ])
        case .stuck(let key, let title, let state, let hours):
            return .object([
                "type": .string("stuck"),
                "key": .string(key),
                "title": .string(title),
                "state": .string(state.rawValue),
                "hours": .number(Double(hours)),
            ])
        case .connectionChanged(let from, let to):
            return .object([
                "type": .string("connectionChanged"),
                "from": .string(connectionName(from)),
                "to": .string(connectionName(to)),
            ])
        }
    }
}

/// Watch events in `after.activity` whose cursor is not in `before.activity`, oldest first
/// (activity is newest-first, so this reverses). Never looks at anything else.
public func newWatchEvents(before: BoardState, after: BoardState) -> [WatchEvent] {
    let beforeCursors = Set(before.activity.map(\.cursor))
    let newEvents = after.activity.filter { !beforeCursors.contains($0.cursor) }
    return Array(newEvents.reversed())
}

/// `newWatchEvents` as `.watch` envelopes, then `derived` in the given order, all with board/team/name.
public func hookEnvelopes(board: String, team: String, name: String,
                          before: BoardState, after: BoardState, derived: [DerivedEvent]) -> [HookEnvelope] {
    let watch = newWatchEvents(before: before, after: after).map {
        HookEnvelope(board: board, team: team, name: name, payload: .watch($0))
    }
    let derived = derived.map {
        HookEnvelope(board: board, team: team, name: name, payload: .derived($0))
    }
    return watch + derived
}

/// A hook's stdout -> actions. Each non-empty line that is a JSON object with at least one
/// of `notify`, `sound`, `bounce` equal to `true` becomes one `RuleAction(title: title ?? board,
/// body: body ?? "", notify:, sound:, bounce:)`. Missing flags are false. Non-JSON lines,
/// objects without a true flag and blank lines produce nothing.
public func parseHookOutput(_ stdout: String, board: String) -> [RuleAction] {
    var actions: [RuleAction] = []
    for rawLine in stdout.split(separator: "\n", omittingEmptySubsequences: false) {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { continue }
        guard let data = line.data(using: .utf8),
              let value = try? LLLJSON.decode(JSONValue.self, from: data),
              case .object(let obj) = value else { continue }
        func flag(_ key: String) -> Bool {
            if case .bool(let b)? = obj[key] { return b }
            return false
        }
        let notify = flag("notify")
        let sound = flag("sound")
        let bounce = flag("bounce")
        guard notify || sound || bounce else { continue }
        let title: String
        if case .string(let t)? = obj["title"] { title = t } else { title = board }
        let body: String
        if case .string(let b)? = obj["body"] { body = b } else { body = "" }
        actions.append(RuleAction(title: title, body: body, notify: notify, sound: sound, bounce: bounce))
    }
    return actions
}
