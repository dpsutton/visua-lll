import SwiftUI
import LLLCore
import LLLClient

/// The attention view: what is waiting for me, what is mine, and which bots are working.
struct AttentionView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }

    private var state: BoardState { entry.session.state }
    private var attentionData: Attention { LLLCore.attention(state) }
    private var waitingDirectorIssues: [Issue] { waitingOnDirector(state) }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 22) {
                if !waitingDirectorIssues.isEmpty {
                    waitingDirectorSection
                }
                waitingSection
                mineSection
                botsSection
                Spacer(minLength: 8)
            }
            .padding(.bottom, 16)
        }
    }

    // MARK: - sections

    private var waitingDirectorSection: some View {
        section("WAITING ON DIRECTOR", waitingDirectorIssues.count, empty: "") {
            LazyVStack(spacing: 8) {
                ForEach(waitingDirectorIssues, id: \.id) { issue in
                    IssueCard(issue: issue, state: state, onSelect: onSelect)
                }
            }
        }
    }

    private var waitingSection: some View {
        section("WAITING FOR ME", attentionData.waiting.count, empty: "Nothing waiting") {
            LazyVStack(spacing: 8) {
                ForEach(attentionData.waiting, id: \.id) { issue in
                    IssueCard(issue: issue, state: state, onSelect: onSelect)
                }
            }
        }
    }

    private var mineSection: some View {
        section("MINE", attentionData.mine.count, empty: "Nothing assigned") {
            LazyVStack(spacing: 8) {
                ForEach(attentionData.mine, id: \.id) { issue in
                    IssueCard(issue: issue, state: state, onSelect: onSelect)
                }
            }
        }
    }

    private var botsSection: some View {
        section("BOTS WORKING NOW", attentionData.bots.count, empty: "No bots holding claims") {
            LazyVStack(spacing: 8) {
                ForEach(attentionData.bots, id: \.memberID) { activity in
                    BotActivityRow(activity: activity, onSelect: onSelect)
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ count: Int, empty: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Palette.muted)
                Text("\(count)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Palette.muted)
                Spacer()
            }
            Palette.line
                .frame(height: 1)
                .frame(maxWidth: .infinity)
            if count == 0 {
                Text(empty)
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
            } else {
                content()
            }
        }
    }
}

/// One bot row: bot name + agent label, then the issue key (monospaced) and title.
struct BotActivityRow: View {
    let activity: BotActivity
    var onSelect: (String) -> Void = { _ in }

    var body: some View {
        Button(action: { onSelect(activity.issueKey) }) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center, spacing: 7) {
                    Image(systemName: "cpu")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.accent)
                    Text(activity.name)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Palette.text)
                        .lineLimit(1)
                    if !activity.agent.isEmpty {
                        Text(activity.agent)
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if activity.mine {
                        Text("mine")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Palette.accent.opacity(0.16), in: Capsule())
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(activity.issueKey)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                    Text(activity.issueTitle)
                        .font(.callout)
                        .foregroundStyle(Palette.text)
                        .lineLimit(2)
                        .truncationMode(.tail)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.panel, in: RoundedRectangle(cornerRadius: 9))
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(Palette.line, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .help(activity.issueTitle)
        .disabled(activity.issueKey.isEmpty)
    }
}
