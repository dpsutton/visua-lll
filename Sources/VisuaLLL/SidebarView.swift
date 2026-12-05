import SwiftUI
import LLLCore
import LLLClient

/// The live sidebar: every discovered board, most waiting-for-me first.
struct SidebarView: View {
    let workbench: Workbench
    @Binding var selection: String?

    var body: some View {
        VStack(spacing: 0) {
            if workbench.hasRefreshed && workbench.entries.isEmpty {
                SidebarEmptyState(workbench: workbench)
            }
            List(selection: $selection) {
                ForEach(workbench.sorted) { entry in
                    SidebarRow(entry: entry)
                        .tag(entry.id)
                }
            }
            .listStyle(.sidebar)
        }
        .frame(minWidth: 280, maxWidth: 360)
    }
}

struct SidebarRow: View {
    let entry: Workbench.Entry

    var body: some View {
        let state = entry.session.state
        let summary = sidebarSummary(state)
        HStack(alignment: .top, spacing: 10) {
            ConnectionDot(connection: state.connection)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.name)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(entry.ref.teamKey)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(spacing: 6) {
                    Text("\(summary.inProgress) in progress · \(summary.inReview) in review")
                    if !summary.activeBots.isEmpty {
                        Image(systemName: "cpu")
                            .font(.system(size: 9))
                        Text(summary.activeBots.joined(separator: ", "))
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer()
            if summary.waitingForMe > 0 {
                Text("\(summary.waitingForMe)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.accentColor, in: Capsule())
            }
        }
        .padding(.vertical, 4)
        .contentShape(RoundedRectangle(cornerRadius: 6))
        .listRowInsets(EdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10))
        .padding(.horizontal, 6)
    }
}

/// Why there are no boards: shown when the refresh finished and nothing is listed.
struct SidebarEmptyState: View {
    let workbench: Workbench

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: workbench.lllPath == nil ? "wrench.and.screwdriver" : "server.rack")
                .font(.system(size: 24))
                .foregroundStyle(.secondary)
            Text(workbench.lllPath == nil ? "lll not found" : "No boards yet")
                .font(.headline)
            if workbench.lllPath == nil {
                Text("Install lll or put its directory on PATH.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if workbench.servers.isEmpty {
                Text("Log in with lll login, or start a board with lll new.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(workbench.servers.filter { $0.failure != nil }, id: \.url) { server in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(server.url)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                        Text(server.failure?.diagnostic?.reason ?? "unreachable")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
    }
}
