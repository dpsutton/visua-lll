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
                Text("Graph").tag(Mode.graph)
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

/// The plain-language banner for a board's connection, shown above the mode content.
/// nil from Plain.connection means nothing to say (live or connecting): no banner.
struct ConnectionBanner: View {
    let entry: Workbench.Entry

    private var state: BoardState { entry.session.state }

    @ViewBuilder
    var body: some View {
        if let text = Plain.connection(state.connection, url: entry.ref.apiURL, remote: entry.serverID != nil) {
            banner(text, icon: icon(for: state.connection))
        }
    }

    private func icon(for connection: Connection) -> String {
        switch connection {
        case .needsLogin: return "key.fill"
        case .offline: return "wifi.slash"
        default: return "arrow.triangle.2.circlepath"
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
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(12)
        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }
}
