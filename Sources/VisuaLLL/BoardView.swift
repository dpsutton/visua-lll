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
                HStack(alignment: .top, spacing: 16) {
                    ForEach(columns(state), id: \.state.rawValue) { column in
                        ColumnView(column: column, state: state)
                            .frame(width: 260)
                    }
                }
                .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(20)
    }

    private func header(state: BoardState) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(entry.name)
                    .font(.system(size: 20, weight: .semibold, design: .default))
                Text(entry.ref.teamKey)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                ConnectionDot(connection: state.connection)
                Text(connectionText(state.connection))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("·")
                    .foregroundStyle(.secondary)
                Text("\(state.issues.count) issue\(state.issues.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func banners(state: BoardState) -> some View {
        switch state.connection {
        case .needsLogin:
            banner("Not logged in to this server. Run lll login in a terminal, then switch back here.",
                   icon: "key.fill", tint: .orange)
        case .offline(let diagnostic):
            banner("Offline: \(diagnostic?.reason ?? "unavailable"). Retrying.",
                   icon: "wifi.slash", tint: .red)
        default:
            EmptyView()
        }
    }

    private func banner(_ text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(tint)
            Text(text)
                .font(.callout)
                .foregroundStyle(.primary)
            Spacer()
        }
        .padding(12)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    private func connectionText(_ connection: Connection) -> String {
        switch connection {
        case .connecting: return "Connecting…"
        case .live: return "Live"
        case .reconnecting: return "Reconnecting…"
        case .offline: return "Offline"
        case .needsLogin: return "Not logged in"
        }
    }
}

struct ConnectionDot: View {
    let connection: Connection

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 9, height: 9)
            .help(helpText)
    }

    private var color: Color {
        switch connection {
        case .live: return .green
        case .connecting, .reconnecting: return .yellow
        case .offline: return .red
        case .needsLogin: return .orange
        }
    }

    private var helpText: String {
        switch connection {
        case .connecting: return "Connecting"
        case .live: return "Live"
        case .reconnecting: return "Reconnecting"
        case .offline: return "Offline"
        case .needsLogin: return "Needs login"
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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text("\(column.issues.count)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Divider()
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
