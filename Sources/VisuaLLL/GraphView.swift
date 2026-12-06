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

// MARK: - graph card state marks

/// True when the issue carries the needs-director label (case-insensitive), the same rule as board cards.
func graphNeedsDirector(_ issue: Issue) -> Bool {
    issue.labelNames.contains { $0.caseInsensitiveCompare(needsDirectorLabel) == .orderedSame }
}

/// The amber hand marking an issue that waits on the director — the same style as board cards.
struct GraphDirectorHand: View {
    var body: some View {
        Image(systemName: "hand.raised.fill")
            .font(.system(size: 10))
            .foregroundStyle(.orange)
            .help("Waiting on director")
    }
}

/// The "claimed: NAME" capsule — the same style as board cards.
struct GraphClaimCapsule: View {
    let claim: Claim

    var body: some View {
        Text("claimed: \(claim.holder)")
            .font(.caption2.weight(.medium))
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Palette.accent.opacity(0.16), in: Capsule())
            .lineLimit(1)
            .truncationMode(.tail)
            .fixedSize(horizontal: true, vertical: false)
            .help("Claimed by \(claim.holder)")
    }
}
