import Foundation

// Signature is director-provided (task 012). Workers: fill in the body only.

/// One short human sentence for an activity-feed row, without the key, author or time
/// (the row shows those separately). Pure. Rules and examples: tasks/012-attention-activity-detail.md.
public func describe(_ event: WatchEvent) -> String {
    switch event.topic {
    case "issues":
        return describeIssue(event)
    case "comments":
        return describeComments(event)
    case "claims":
        return describeClaims(event)
    default:
        return "\(event.topic) \(event.action)"
    }
}

// MARK: - helpers

private func stringValue(_ value: JSONValue?) -> String? {
    if case .string(let s)? = value { return s }
    return nil
}

private func intValue(_ value: JSONValue?) -> Int? {
    if case .number(let d)? = value { return Int(d) }
    return nil
}

private func change(_ event: WatchEvent, _ field: String) -> Change? {
    event.changes[field]
}

// MARK: - issues

private func describeIssue(_ event: WatchEvent) -> String {
    switch event.action {
    case "create":
        if let title = stringValue(change(event, "title")?.to) {
            return "created “\(title)”"
        }
        return "created"
    case "delete":
        if let title = stringValue(change(event, "title")?.from) {
            return "deleted “\(title)”"
        }
        return "deleted"
    case "update":
        return describeIssueUpdate(event)
    default:
        return "\(event.topic) \(event.action)"
    }
}

private func describeIssueUpdate(_ event: WatchEvent) -> String {
    let priorityName = ["none", "urgent", "high", "medium", "low"]
    let phrases = event.changes.keys.sorted().map { field -> String in
        let change = event.changes[field]!
        switch field {
        case "state":
            let from = stringValue(change.from) ?? "?"
            let to = stringValue(change.to) ?? "?"
            return "state: \(from) → \(to)"
        case "priority":
            let from = intValue(change.from).map { priorityName[safe: $0] ?? "\($0)" } ?? "?"
            let to = intValue(change.to).map { priorityName[safe: $0] ?? "\($0)" } ?? "?"
            return "priority: \(from) → \(to)"
        case "title":
            if let to = stringValue(change.to) {
                return "renamed to “\(to)”"
            }
            return "title changed"
        default:
            return "\(field) changed"
        }
    }
    return phrases.isEmpty ? "changed" : phrases.joined(separator: ", ")
}

private extension Array {
    /// `safe` subscript: nil when out of bounds instead of crashing.
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - comments

private func describeComments(_ event: WatchEvent) -> String {
    switch event.action {
    case "create":
        guard let body = stringValue(change(event, "body")?.to) else { return "commented" }
        let firstLine = body.split(separator: "\n", omittingEmptySubsequences: false)
            .map { String($0) }
            .first ?? ""
        if firstLine.isEmpty { return "commented" }
        if firstLine.count > 80 {
            let cut = String(firstLine.prefix(80))
            return "commented: \(cut)…"
        }
        return "commented: \(firstLine)"
    case "update":
        return "edited a comment"
    case "delete":
        return "deleted a comment"
    default:
        return "\(event.topic) \(event.action)"
    }
}

// MARK: - claims

private func describeClaims(_ event: WatchEvent) -> String {
    switch event.action {
    case "create": return "claimed"
    case "update": return "renewed the claim"
    case "delete": return "released the claim"
    default: return "\(event.topic) \(event.action)"
    }
}
