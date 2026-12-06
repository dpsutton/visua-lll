import SwiftUI
import LLLCore
import LLLClient

/// A board's open work drawn as a layered DAG. All geometry and views live in GraphCanvas;
/// this is the standalone Graph mode wrapper, with the direction picker in its header.
struct GraphView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }
    /// Session-only override for snapshot mode — never written to UserDefaults.
    var directionOverride: String? = nil

    @AppStorage("graphDirection") private var storedDirection = "logjam"

    private var state: BoardState { entry.session.state }

    private var direction: String { directionOverride ?? storedDirection }

    /// Writes the stored preference (UserDefaults) — the live setting the View menu
    /// and the segmented picker share. Snapshot mode never fires this (no interaction).
    private var directionBinding: Binding<String> {
        Binding(get: { direction }, set: { storedDirection = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            GraphCanvas(model: graph(state), state: state, onSelect: onSelect, direction: direction)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Direction")
                .font(.caption)
                .foregroundStyle(Palette.muted)
            Picker("Direction", selection: directionBinding) {
                Text("Logjam ◀").tag(GraphDirection.logjam)
                Text("Unlocks ▶").tag(GraphDirection.unlocks)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 230)
            Text(direction == GraphDirection.logjam
                 ? "blockers on the right, backpressure piles left"
                 : "blockers on the left, waiters pile right")
                .font(.caption)
                .foregroundStyle(Palette.muted)
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }
}
