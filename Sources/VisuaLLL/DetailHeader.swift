import SwiftUI
import LLLCore
import LLLClient

/// The board-name line over the detail area, with the mode picker on the right.
struct DetailHeader: View {
    let entry: Workbench.Entry
    @Binding var mode: Mode

    private var state: BoardState { entry.session.state }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(entry.name)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(connectionText(state.connection))
                .font(.caption)
                .foregroundStyle(Palette.muted)
            Spacer()
            Picker("", selection: $mode) {
                Text("Board").tag(Mode.board)
                Text("Attention").tag(Mode.attention)
                Text("Activity").tag(Mode.activity)
            }
            .pickerStyle(.segmented)
        }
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

/// The orange needs-login / offline banner, shown above the mode content.
struct ConnectionBanner: View {
    let state: BoardState

    @ViewBuilder
    var body: some View {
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
}
