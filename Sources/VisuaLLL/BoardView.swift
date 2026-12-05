import SwiftUI
import LLLCore
import LLLClient

/// One board: header + five state columns, read-only.
struct BoardView: View {
    let entry: Workbench.Entry

    private var state: BoardState { entry.session.state }

    var body: some View {
        let state = self.state
        VStack(alignment: .leading, spacing: 12) {
            header(state: state)
            banners(state: state)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(columns(state), id: \.state.rawValue) { column in
                        ColumnView(column: column, state: state)
                            .frame(width: 280)
                    }
                }
                .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .padding(.bottom, 24)
    }

    private func header(state: BoardState) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(entry.name)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(connectionText(state.connection))
                .font(.caption)
                .foregroundStyle(Palette.muted)
        }
    }

    @ViewBuilder
    private func banners(state: BoardState) -> some View {
        switch state.connection {
        case .needsLogin:
            banner("Not logged in to this server. Run lll login in a terminal, then switch back here.",
                   icon: "key.fill")
        case .offline(let diagnostic):
            banner("Offline: \(diagnostic?.reason ?? "unavailable"). Retrying.",
                   icon: "wifi.slash")
        default:
            EmptyView()
        }
    }

    private func banner(_ text: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(.orange)
            Text(text)
                .font(.caption)
                .foregroundStyle(.orange)
            Spacer()
        }
        .padding(12)
        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }

    private func connectionText(_ connection: Connection) -> String {
        switch connection {
        case .connecting: return "Connecting…"
        case .live: return "Live"
        case .reconnecting: return "Reconnecting…"
        case .offline(let diagnostic): return diagnostic.map { "Offline: \($0.reason)" } ?? "Offline"
        case .needsLogin: return "Not logged in"
        }
    }
}

struct ColumnView: View {
    let column: BoardColumn
    let state: BoardState

    private var title: String {
        switch column.state {
        case .backlog: return "Backlog"
        case .todo: return "Todo"
        case .inProgress: return "In Progress"
        case .inReview: return "In Review"
        case .done: return "Done"
        default: return "Backlog"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Palette.muted)
                Text("\(column.issues.count)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Palette.muted)
                Spacer()
            }
            Palette.line
                .frame(height: 1)
                .frame(maxWidth: .infinity)
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(column.issues, id: \.id) { issue in
                        IssueCard(issue: issue, state: state)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}
