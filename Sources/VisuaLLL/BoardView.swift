import SwiftUI
import LLLCore
import LLLClient

/// One board's columns: five state columns of IssueCards.
///
/// Board mode morphs into the graph layer (task 020): hold ⌘G and the cards fade out as the
/// graph fades in — the ready/blocked relationship of the same work re-arranged in one coordinate
/// space. Release to morph back. The board's scroll position, selection and state are untouched.
struct BoardView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }
    /// Snapshot mode passes true so the held state renders without a key press.
    var snapshotHoldGraph: Bool = false
    /// Session-only override for snapshot mode — never written to UserDefaults.
    var directionOverride: String? = nil

    /// True after the board has settled on screen (and on a real key press) — drives the
    /// morph. In snapshot mode the same flip happens automatically a beat after launch so
    /// the capture shows the held state.
    @State private var held = false
    @State private var gDown = false
    @State private var keyMonitor: Any? = nil

    @AppStorage("graphDirection") private var storedDirection = GraphDirection.logjam

    init(entry: Workbench.Entry, onSelect: @escaping (String) -> Void = { _ in },
         snapshotHoldGraph: Bool = false, directionOverride: String? = nil) {
        self.entry = entry
        self.onSelect = onSelect
        self.snapshotHoldGraph = snapshotHoldGraph
        self.directionOverride = directionOverride
    }

    private var state: BoardState { entry.session.state }

    private var direction: String { directionOverride ?? storedDirection }

    var body: some View {
        let state = self.state
        let model = graph(state)
        return ZStack(alignment: .topLeading) {
            boardLayer(columns(state), state, held: held)
            if held, !model.nodes.isEmpty {
                GraphCanvas(model: model, state: state, onSelect: onSelect, direction: direction)
                    .transition(.opacity)
                    .offset(y: held ? 0 : 18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: held)
        .onAppear(perform: installKeyMonitor)
        .onDisappear(perform: removeKeyMonitor)
    }

    // MARK: - layers

    private func boardLayer(_ cols: [BoardColumn], _ state: BoardState, held: Bool) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(cols, id: \.state.rawValue) { column in
                    ColumnView(column: column, state: state, onSelect: onSelect, held: held)
                        .frame(width: 280)
                }
            }
            .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - key handling

    private func installKeyMonitor() {
        // Snapshot mode: hold the morph a beat after the board settles, so the capture
        // shows the held state.
        if snapshotHoldGraph {
            Task {
                try? await Task.sleep(nanoseconds: 150_000_000)
                held = true
            }
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { event in
            switch event.type {
            case .keyDown where event.characters?.lowercased() == "g" && event.modifierFlags.contains(.command):
                if !event.isARepeat {
                    held = true
                    gDown = true
                }
                return nil // consume ⌘G so the app doesn't beep
            case .keyUp where event.characters?.lowercased() == "g" && event.modifierFlags.contains(.command):
                held = false
                gDown = false
                return nil // consume
            case .flagsChanged:
                if gDown && !event.modifierFlags.contains(.command) {
                    held = false
                    gDown = false
                }
                return event
            default:
                return event
            }
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor { NSEvent.removeMonitor(monitor) }
        keyMonitor = nil
    }
}

struct ColumnView: View {
    let column: BoardColumn
    let state: BoardState
    var onSelect: (String) -> Void = { _ in }
    var held: Bool = false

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
        VStack(alignment: .leading, spacing: 10) {
            header
                .opacity(held ? 0 : 1)
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(column.issues, id: \.id) { issue in
                        card(for: issue)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    @ViewBuilder
    private func card(for issue: Issue) -> some View {
        let card = IssueCard(issue: issue, state: state, onSelect: onSelect)
        card.opacity(held ? 0 : 1)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Palette.muted)
                Text("\(column.issues.count)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Palette.muted)
                Spacer()
            }
            Palette.line
                .frame(height: 1)
                .frame(maxWidth: .infinity)
        }
    }
}
