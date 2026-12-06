import SwiftUI
import LLLCore
import LLLClient

/// The live sidebar: every discovered board, most waiting-for-me first.
struct SidebarView: View {
    let workbench: Workbench
    @Binding var selection: String?
    @Binding var showingAdd: Bool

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
            Button {
                showingAdd = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.muted)
            }
            .buttonStyle(.plain)
            .help("Add Board…")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    // MARK: - Rows

    private var rows: some View {
        ScrollView(.vertical, showsIndicators: false) {
            if workbench.hasRefreshed && workbench.sorted.isEmpty {
                Text("No boards yet")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
            } else {
                VStack(spacing: 6) {
                    ForEach(workbench.sorted) { entry in
                        SidebarRow(workbench: workbench,
                                   entry: entry,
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
    let workbench: Workbench
    let entry: Workbench.Entry
    let isSelected: Bool
    let onTap: () -> Void

    private var state: BoardState { entry.session.state }
    private var summary: SidebarSummary { sidebarSummary(state) }
    private var connection: Connection { state.connection }

    /// The plain words for the dot, falling back to a short Live/Connecting… answer.
    private var dotHelp: String {
        if let text = Plain.connection(connection, url: entry.ref.apiURL, remote: entry.serverID != nil) {
            return text
        }
        switch connection {
        case .live: return "Live"
        case .connecting: return "Connecting…"
        default: return "Live"
        }
    }

    private var sortedIds: [String] { workbench.sorted.map(\.id) }
    private var canMoveUp: Bool {
        let ids = sortedIds
        guard let index = ids.firstIndex(of: entry.id) else { return false }
        return index > 0
    }
    private var canMoveDown: Bool {
        let ids = sortedIds
        guard let index = ids.firstIndex(of: entry.id) else { return false }
        return index < ids.count - 1
    }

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
        .contextMenu {
            Button("Move Up") { workbench.move(boardID: entry.id, by: -1) }
                .disabled(!canMoveUp)
            Button("Move Down") { workbench.move(boardID: entry.id, by: 1) }
                .disabled(!canMoveDown)
            Button("Reset Order") { workbench.resetOrder() }
                .disabled(workbench.config.boardOrder.isEmpty)
            Divider()
            Button("Hide Board") { workbench.hide(boardID: entry.id) }
        }
    }

    private var middle: some View {
        VStack(alignment: .leading, spacing: 3) {
            nameLine
            Text("\(summary.inProgress) in progress · \(summary.inReview) in review")
                .font(.caption2)
                .foregroundStyle(Palette.muted)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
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
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            name
            if entry.serverID != nil {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 10))
                    .foregroundStyle(Palette.muted)
                    .help(entry.ref.apiURL)
            }
            if entry.name != entry.ref.teamKey {
                Text(entry.ref.teamKey)
                    .font(.caption.monospaced())
                    .foregroundStyle(Palette.muted)
            }
        }
    }

    private var name: some View {
        Text(entry.name)
            .font(.callout.weight(.semibold))
            .foregroundStyle(Palette.text)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var waitingOnDirectorCount: Int { waitingOnDirector(state).count }

    private var trailing: some View {
        HStack(spacing: 6) {
            // Fixed badges: the counts line keeps its space (see middle).
            if waitingOnDirectorCount > 0 {
                HStack(spacing: 3) {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 11))
                    Text("\(waitingOnDirectorCount)")
                        .font(.caption2.weight(.semibold))
                }
                .foregroundStyle(.orange)
                .help("\(waitingOnDirectorCount) waiting on director")
            }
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
                    .help(dotHelp)
            }
        }
        .fixedSize()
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
