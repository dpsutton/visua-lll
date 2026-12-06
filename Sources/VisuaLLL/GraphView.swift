import SwiftUI
import LLLCore
import LLLClient

/// A board's open work drawn as a layered DAG. All geometry and views live in GraphCanvas;
/// this is the standalone Graph mode wrapper.
struct GraphView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }

    private var state: BoardState { entry.session.state }

    var body: some View {
        GraphCanvas(model: graph(state), state: state, onSelect: onSelect)
    }
}
