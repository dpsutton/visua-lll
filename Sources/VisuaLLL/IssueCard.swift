import SwiftUI
import LLLCore

/// One issue card in a board column.
struct IssueCard: View {
    let issue: Issue
    let state: BoardState
    let onSelect: (String) -> Void

    init(issue: Issue, state: BoardState, onSelect: @escaping (String) -> Void = { _ in }) {
        self.issue = issue
        self.state = state
        self.onSelect = onSelect
    }

    private var priorityMark: String {
        switch issue.priority {
        case 1: return "!!!"
        case 2: return "!!"
        case 3: return "!"
        case 4: return "·"
        default: return ""
        }
    }

    private var priorityColor: Color {
        issue.priority == 1 ? .red : Palette.muted
    }

    private var blocked: Bool {
        isBlocked(issue, in: state)
    }

    private var waitingOnDirector: Bool {
        issue.labelNames.contains { $0.caseInsensitiveCompare(needsDirectorLabel) == .orderedSame }
    }

    private var visibleLabels: [String] {
        issue.labelNames.filter { $0.caseInsensitiveCompare(needsDirectorLabel) != .orderedSame }
    }

    var body: some View {
        Button(action: { onSelect(issue.key) }) {
            card
        }
        .buttonStyle(.plain)
        .help(issue.title)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 8) {
            firstLine
            Text(issue.title)
                .font(.callout)
                .foregroundStyle(Palette.text)
                .lineLimit(3)
            lastLine
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.line, lineWidth: 1)
        }
    }

    private var firstLine: some View {
        HStack(spacing: 6) {
            if !issue.emoji.isEmpty {
                Text(issue.emoji)
                    .font(.system(size: 13))
            }
            Text(issue.key)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Palette.muted)
            if !priorityMark.isEmpty {
                Text(priorityMark)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(priorityColor)
            }
            if blocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.orange)
                    .help("Blocked")
            }
            if waitingOnDirector {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .help("Waiting on director")
            }
            Spacer()
        }
    }

    private var lastLine: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                if !issue.assigneeName.isEmpty {
                    Text(issue.assigneeName)
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                }
                if let claim = issue.claim {
                    Text("claimed: \(claim.holder)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Palette.accent.opacity(0.16), in: Capsule())
                    if !claim.agent.isEmpty {
                        HStack(spacing: 3) {
                            Image(systemName: "cpu")
                                .font(.system(size: 9))
                            Text(claim.agent)
                                .lineLimit(1)
                        }
                        .font(.caption2)
                        .foregroundStyle(Palette.muted)
                    }
                }
                Spacer()
            }
            if !visibleLabels.isEmpty {
                HStack(spacing: 4) {
                    ForEach(visibleLabels, id: \.self) { label in
                        Text(label)
                            .font(.caption2)
                            .foregroundStyle(Palette.muted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.06), in: Capsule())
                    }
                }
            }
        }
    }
}
