import SwiftUI
import LLLCore
import LLLClient

/// The live sidebar: every discovered board, most waiting-for-me first.
struct SidebarView: View {
    let workbench: Workbench
    @Binding var selection: String?

    private var liveBoards: Int {
        workbench.sorted.filter { $0.session.state.connection == .live }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            sectionLabel
            rows
            footer
        }
        .background(Palette.sidebar)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("visua-lll")
                        .font(.headline)
                        .foregroundStyle(Palette.text)
                    Text("LLL BOARDS")
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(1.5)
                        .foregroundStyle(Palette.muted)
                }
            }
        }
        .padding(.top, 44)
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
    }

    // MARK: - Section label

    private var sectionLabel: some View {
        HStack(spacing: 8) {
            Text("BOARDS")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(Palette.muted)
            Spacer()
            Text("\(workbench.sorted.count)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    // MARK: - Rows

    private var rows: some View {
        ScrollView(.vertical, showsIndicators: false) {
            if workbench.hasRefreshed && workbench.entries.isEmpty {
                SidebarEmptyState(workbench: workbench)
            } else {
                VStack(spacing: 6) {
                    ForEach(workbench.sorted) { entry in
                        SidebarRow(entry: entry,
                                   isSelected: entry.id == selection) {
                            selection = entry.id
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 0) {
            Palette.line
                .frame(height: 1)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(workbench.servers.count) server\(workbench.servers.count == 1 ? "" : "s") · \(liveBoards) of \(workbench.sorted.count) live")
                    .font(.caption2)
                    .foregroundStyle(Palette.muted)
                Text(footerVersionLine)
                    .font(.caption2)
                    .foregroundStyle(Palette.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 10)
            .padding(.bottom, 14)
            .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity)
    }

    private var footerVersionLine: String {
        guard let path = workbench.lllPath else { return "lll · not found on PATH" }
        let last = URL(fileURLWithPath: path).lastPathComponent
        return "\(last) \(LLLCoreInfo.targetLLLVersion)"
    }
}

/// One sidebar row: leading icon, name + captions, trailing badge or status dot.
struct SidebarRow: View {
    let entry: Workbench.Entry
    let isSelected: Bool
    let onTap: () -> Void

    private var state: BoardState { entry.session.state }
    private var summary: SidebarSummary { sidebarSummary(state) }
    private var connection: Connection { state.connection }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "rectangle.split.3x1")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.muted)
                    .frame(width: 18)
                middle
                    .frame(maxWidth: .infinity, alignment: .leading)
                trailing
            }
            .padding(12)
            .background(
                isSelected
                    ? AnyView(RoundedRectangle(cornerRadius: 8).fill(Palette.panel)
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.accent.opacity(0.16), lineWidth: 1)))
                    : nil)
        }
        .buttonStyle(.plain)
    }

    private var middle: some View {
        VStack(alignment: .leading, spacing: 3) {
            nameLine
            Text("\(summary.inProgress) in progress · \(summary.inReview) in review")
                .font(.caption2)
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
            if !summary.activeBots.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "cpu")
                        .font(.system(size: 9))
                    Text(summary.activeBots.joined(separator: ", "))
                        .lineLimit(1)
                }
                .font(.caption2)
                .foregroundStyle(Palette.muted)
            }
        }
    }

    @ViewBuilder private var nameLine: some View {
        if entry.name != entry.ref.teamKey {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                name
                Text(entry.ref.teamKey)
                    .font(.caption.monospaced())
                    .foregroundStyle(Palette.muted)
            }
        } else {
            name
        }
    }

    private var name: some View {
        Text(entry.name)
            .font(.callout.weight(.semibold))
            .foregroundStyle(Palette.text)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var trailing: some View {
        Group {
            if summary.waitingForMe > 0 {
                Text("\(summary.waitingForMe)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.sidebar)
                    .frame(width: 24, height: 18)
                    .background(Palette.accent, in: Capsule())
            } else {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
                    .frame(width: 24, height: 18)
            }
        }
    }

    private var statusColor: Color {
        switch connection {
        case .live: return Palette.accent
        case .connecting, .reconnecting: return .yellow
        case .offline: return .red
        case .needsLogin: return .orange
        }
    }
}

/// Why there are no boards: shown when the refresh finished and nothing is listed.
struct SidebarEmptyState: View {
    let workbench: Workbench

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: workbench.lllPath == nil ? "wrench.and.screwdriver" : "server.rack")
                .font(.system(size: 24))
                .foregroundStyle(Palette.muted)
            Text(workbench.lllPath == nil ? "lll not found" : "No boards yet")
                .font(.headline)
                .foregroundStyle(Palette.text)
            if workbench.lllPath == nil {
                Text("Install lll or put its directory on PATH.")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            } else if workbench.servers.isEmpty {
                Text("Log in with lll login, or start a board with lll new.")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            } else {
                ForEach(workbench.servers.filter { $0.failure != nil }, id: \.url) { server in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(server.url)
                            .font(.caption2.monospaced())
                            .foregroundStyle(Palette.muted)
                        Text(server.failure?.diagnostic?.reason ?? "unreachable")
                            .font(.caption2)
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .padding(16)
    }
}
