import SwiftUI
import LLLCore
import LLLClient

/// A board's open work drawn as a layered DAG: blocked_by edges (A → B: B waits for A),
/// parent edges in a lighter style, the ready frontier marked and a capsule count per node.
/// Views only: every fact comes from GraphModel, never from issues.
struct GraphView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }

    var body: some View {
        let model = graph(entry.session.state)
        if model.nodes.isEmpty {
            Text("No open work on this board.")
                .font(.callout)
                .foregroundStyle(Palette.muted)
                .padding(24)
        } else {
            headlineRow(model)
        }
    }

    private func headlineRow(_ model: GraphModel) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Palette.accent)
                .frame(width: 7, height: 7)
            Text("\(model.readyCount) ready")
                .font(.callout)
                .foregroundStyle(Palette.text)
            if let headline = bottleneckHeadline(model) {
                Text("·")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
                Text(headline)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Palette.text)
            }
            Spacer()
            Text("— blocks   ┄ parent   ● ready")
                .font(.caption)
                .foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }
}
