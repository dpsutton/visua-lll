import SwiftUI
import LLLCore
import LLLClient

/// The right-edge panel for one issue: description, comments, docs.
/// Read-only; the model owns the fetching.
struct IssueDetailPanel: View {
    let entry: Workbench.Entry
    let model: IssueDetailModel?
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            closeRow
            ScrollView(.vertical, showsIndicators: false) {
                content
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
            }
        }
        .background(Palette.panel)
        .frame(maxHeight: .infinity)
    }

    // MARK: - close button

    private var closeRow: some View {
        HStack {
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.muted)
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help("Close (Esc)")
        }
        .padding(.top, 12)
        .padding(.trailing, 14)
        .padding(.leading, 14)
    }

    // MARK: - content per phase

    @ViewBuilder
    private var content: some View {
        switch model?.phase {
        case .idle, .loading, .none:
            loadingView
        case .gone:
            goneView
        case .failed(let failure):
            failedView(failure)
        case .loaded(let detail):
            loadedContent(detail)
        }
    }

    private var loadingView: some View {
        VStack {
            Spacer()
            Text("Loading…")
                .font(.callout)
                .foregroundStyle(Palette.muted)
            Spacer()
        }
        .frame(maxWidth: .infinity, minHeight: 420)
    }

    private var goneView: some View {
        VStack {
            Spacer()
            Text("This issue no longer exists.")
                .font(.callout)
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity, minHeight: 420)
    }

    private func failedView(_ failure: CommandFailure) -> some View {
        VStack {
            Spacer()
            Text("Could not load: \(failureReason(failure))")
                .font(.callout)
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .frame(maxWidth: .infinity, minHeight: 420)
        .padding(.horizontal, 8)
    }

    private func failureReason(_ failure: CommandFailure) -> String {
        if let diagnostic = failure.diagnostic, !diagnostic.reason.isEmpty {
            return diagnostic.reason
        }
        return "exit code \(failure.exitCode)"
    }

    // MARK: - loaded

    private func loadedContent(_ detail: IssueDetail) -> some View {
        let issue = detail.issue
        return VStack(alignment: .leading, spacing: 18) {
            header(issue)
            metaSection(issue, detail)
            childrenSection(detail)
            descriptionSection(issue)
            commentsSection(detail)
            docsSection(detail)
        }
    }

    // MARK: - header

    private func header(_ issue: Issue) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(issue.key)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Palette.muted)
                Text(stateName(issue.state))
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(Palette.muted)
                if !priorityMark(issue.priority).isEmpty {
                    Text(priorityMark(issue.priority))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(priorityColor(issue.priority))
                }
                Spacer()
            }
            Text(issue.title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stateName(_ state: IssueState) -> String {
        switch state {
        case .backlog: return "BACKLOG"
        case .todo: return "TODO"
        case .inProgress: return "IN PROGRESS"
        case .inReview: return "IN REVIEW"
        case .done: return "DONE"
        case .cancelled: return "CANCELLED"
        case .unknown: return "UNKNOWN"
        }
    }

    private func priorityMark(_ priority: Int) -> String {
        switch priority {
        case 1: return "!!!"
        case 2: return "!!"
        case 3: return "!"
        case 4: return "·"
        default: return ""
        }
    }

    private func priorityColor(_ priority: Int) -> Color {
        priority == 1 ? .red : Palette.muted
    }

    // MARK: - meta lines

    private func metaSection(_ issue: Issue, _ detail: IssueDetail) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if !issue.assigneeName.isEmpty {
                metaRow("assignee", issue.assigneeName)
            }
            if !issue.creatorName.isEmpty {
                metaRow("creator", issue.creatorName)
            }
            if !issue.labelNames.isEmpty {
                metaRow("labels", issue.labelNames.joined(separator: ", "))
            }
            if !issue.projectName.isEmpty {
                metaRow("project", issue.projectName)
            }
            if let claim = issue.claim {
                metaRow("claim", claim.agent.isEmpty ? claim.holder : "\(claim.holder) (\(claim.agent))")
            }
            if let blockedBy = blockedByValue(detail) {
                metaRow("blocked by", blockedBy)
            }
            if !detail.finishedBlockerKeys.isEmpty {
                metaRow("was blocked by", detail.finishedBlockerKeys.joined(separator: ", "), muted: true)
            }
        }
    }

    /// The "blocked by" line: only still-open blockers (plus a quiet count of
    /// missing blocker refs, which still block). `nil` when there is nothing to show.
    private func blockedByValue(_ detail: IssueDetail) -> String? {
        var parts = detail.openBlockerKeys
        if detail.missingBlockerCount > 0 {
            parts.append("\(detail.missingBlockerCount) not visible")
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private func metaRow(_ label: String, _ value: String, muted: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(1.2)
                .foregroundStyle(Palette.muted)
                .frame(width: 84, alignment: .leading)
            Text(value)
                .font(.caption)
                .foregroundStyle(muted ? Palette.muted : Palette.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - children

    @ViewBuilder
    private func childrenSection(_ detail: IssueDetail) -> some View {
        let children = children(of: detail.issue.id, in: entry.session.state)
        if !children.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("CHILDREN", children.count)
                ForEach(children, id: \.id) { child in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(child.key)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                        Text(child.title)
                            .font(.caption)
                            .foregroundStyle(Palette.text)
                            .lineLimit(2)
                            .truncationMode(.tail)
                    }
                }
            }
        }
    }

    // MARK: - description

    @ViewBuilder
    private func descriptionSection(_ issue: Issue) -> some View {
        let description = issue.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !description.isEmpty {
            markdown(description)
                .font(.callout)
                .foregroundStyle(Palette.text)
                .textSelection(.enabled)
        }
    }

    // MARK: - comments

    private func commentsSection(_ detail: IssueDetail) -> some View {
        let comments = detail.comments
        return VStack(alignment: .leading, spacing: 8) {
            sectionLabel("COMMENTS", comments.count)
            if comments.isEmpty {
                Text("No comments yet.")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
            } else {
                ForEach(comments, id: \.id) { comment in
                    commentCard(comment)
                }
            }
        }
    }

    private func commentCard(_ comment: Comment) -> some View {
        let serverRecord = comment.serverRecord
        let name = comment.authorName.isEmpty ? comment.author : comment.authorName
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(name)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(serverRecord ? Palette.muted : Palette.text)
                    .italic(serverRecord)
                if !comment.agent.isEmpty {
                    Text("(\(comment.agent))")
                        .font(.caption2)
                        .foregroundStyle(Palette.muted)
                        .italic(serverRecord)
                }
                Spacer()
                if let date = comment.updated ?? comment.created {
                    Text(date, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(Palette.muted)
                }
            }
            markdown(comment.body)
                .font(.callout)
                .foregroundStyle(serverRecord ? Palette.muted : Palette.text)
                .italic(serverRecord)
                .textSelection(.enabled)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.line, lineWidth: 1)
        }
    }

    // MARK: - docs

    private func docsSection(_ detail: IssueDetail) -> some View {
        let docs = detail.docs + detail.findings
        return VStack(alignment: .leading, spacing: 8) {
            sectionLabel("DOCS", docs.count)
            if docs.isEmpty {
                Text("No docs or findings.")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
            } else {
                ForEach(docs, id: \.slug) { doc in
                    docRow(doc)
                }
            }
        }
    }

    private func docRow(_ doc: Doc) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: { Task { await model?.loadDoc(slug: doc.slug) } }) {
                HStack(alignment: .center, spacing: 8) {
                    if !doc.kind.isEmpty {
                        Text(doc.kind.uppercased())
                            .font(.system(size: 9, weight: .semibold))
                            .tracking(1.5)
                            .foregroundStyle(Palette.muted)
                    }
                    Text(doc.title)
                        .font(.callout)
                        .foregroundStyle(Palette.text)
                        .lineLimit(2)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 9))
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(Palette.line, lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
            .help(doc.title)
            if let body = model?.docBodies[doc.slug] {
                markdown(body)
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                    .textSelection(.enabled)
                    .padding(.horizontal, 4)
            }
        }
    }

    // MARK: - shared

    @ViewBuilder
    private func sectionLabel(_ title: String, _ count: Int) -> some View {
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
        }
    }
}
