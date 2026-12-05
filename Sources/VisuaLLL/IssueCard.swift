import SwiftUI
import LLLCore

/// One issue card in a board column.
struct IssueCard: View {
    let issue: Issue
    let state: BoardState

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
        issue.priority == 1 ? .red : .secondary
    }

    private var blocked: Bool {
        isBlocked(issue, in: state)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            firstLine
            Text(issue.title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(3)
            lastLine
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        }
        .help(issue.title)
    }

    private var firstLine: some View {
        HStack(spacing: 6) {
            if !issue.emoji.isEmpty {
                Text(issue.emoji)
                    .font(.system(size: 13))
            }
            Text(issue.key)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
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
            Spacer()
        }
    }

    private var lastLine: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                if !issue.assigneeName.isEmpty {
                    Text(issue.assigneeName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let claim = issue.claim {
                    Text("claimed: \(claim.holder)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.18), in: Capsule())
                    if !claim.agent.isEmpty {
                        HStack(spacing: 3) {
                            Image(systemName: "cpu")
                                .font(.system(size: 9))
                            Text(claim.agent)
                                .lineLimit(1)
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            if !issue.labelNames.isEmpty {
                HStack(spacing: 4) {
                    ForEach(issue.labelNames, id: \.self) { label in
                        Text(label)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                }
            }
        }
    }
}
