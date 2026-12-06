import SwiftUI
import LLLCore
import LLLClient

/// ⌘K search panel for one board: a TextField (focused on open) and the hits below it.
/// Create one SearchModel per open panel (RootView owns the lifecycle); this view is a view.
struct SearchPanel: View {
    let entry: Workbench.Entry
    let model: SearchModel
    @Binding var queryText: String
    let onClose: () -> Void
    let onActivate: (SearchHit) -> Void

    @FocusState private var fieldFocused: Bool

    var body: some View {
        ZStack(alignment: .top) {
            Button { onClose() } label: {
                Color.black.opacity(0.35)
            }
            .buttonStyle(.plain)

            panel
                .padding(.top, 84)
        }
        .onAppear { fieldFocused = true }
        .onKeyPress(.escape) { onClose(); return .handled }
        .onChange(of: queryText) { _, new in model.update(query: new) }
    }

    // MARK: - panel

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.muted)
                TextField("Search this board…", text: $queryText)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .foregroundStyle(Palette.text)
                    .focused($fieldFocused)
                    .onSubmit {
                        if let first = model.hits.first { onActivate(first) }
                    }
                    .onKeyPress(.escape) { onClose(); return .handled }
                Text(entry.name)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .help(entry.name)
            }
            .padding(14)

            Palette.line
                .frame(height: 1)
                .frame(maxWidth: .infinity)

            results
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 560, height: 420)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Palette.line, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 22, y: 10)
    }

    // MARK: - results

    @ViewBuilder
    private var results: some View {
        if model.failure != nil {
            emptyState(text: failureReason(model.failure), icon: "exclamationmark.triangle")
        } else if model.hits.isEmpty {
            emptyState(text: model.isSearching ? "Searching…" : emptyText, icon: "magnifyingglass")
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(model.hits.enumerated()), id: \.offset) { _, hit in
                        hitRow(hit)
                    }
                }
                .padding(10)
            }
        }
    }

    // MARK: - rows

    private func hitRow(_ hit: SearchHit) -> some View {
        Button { onActivate(hit) } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: kindSymbol(hit.kind))
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.muted)
                    .frame(width: 18, alignment: .top)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(hit.group)
                            .font(.caption.monospaced())
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                        if !hit.state.isEmpty {
                            Text(hit.state.uppercased())
                                .font(.system(size: 9, weight: .semibold))
                                .tracking(1.2)
                                .foregroundStyle(Palette.muted)
                        }
                    }
                    Text(hit.title)
                        .font(.callout)
                        .foregroundStyle(Palette.text)
                        .lineLimit(2)
                        .truncationMode(.tail)
                    if let snippet = firstSnippetLine(hit) {
                        Text(snippet)
                            .font(.caption2)
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                Spacer(minLength: 6)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .help(hit.group)
    }

    // MARK: - helpers

    private var emptyText: String {
        model.query.trimmingCharacters(in: .whitespaces).isEmpty
            ? "Type to search the board"
            : "No hits"
    }

    private func emptyState(text: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(Palette.muted)
            Text(text)
                .font(.callout)
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func kindSymbol(_ kind: String) -> String {
        switch kind.lowercased() {
        case "doc": return "doc.text"
        case "comment": return "bubble.left"
        case "issue": return "checklist"
        default: return "doc.text"
        }
    }

    private func firstSnippetLine(_ hit: SearchHit) -> String? {
        guard let line = hit.snippets.first?.lines.first else { return nil }
        var l = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if l.hasPrefix(">") {
            l = String(l.dropFirst(1)).trimmingCharacters(in: .whitespaces)
        }
        return l.isEmpty ? nil : l
    }

    private func failureReason(_ failure: CommandFailure?) -> String {
        guard let failure else { return "Search failed" }
        if let reason = failure.diagnostic?.reason, !reason.isEmpty {
            return "Could not search: \(reason)"
        }
        return "Could not search: exit code \(failure.exitCode)"
    }
}
