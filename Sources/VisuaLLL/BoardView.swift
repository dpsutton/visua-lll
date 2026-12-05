import SwiftUI
import LLLCore
import LLLClient

/// One board's columns: five state columns of IssueCards.
struct BoardView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }

    private var state: BoardState { entry.session.state }

    var body: some View {
        let state = self.state
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(columns(state), id: \.state.rawValue) { column in
                    ColumnView(column: column, state: state, onSelect: onSelect)
                        .frame(width: 280)
                }
            }
            .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ColumnView: View {
    let column: BoardColumn
    let state: BoardState
    var onSelect: (String) -> Void = { _ in }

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
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(column.issues, id: \.id) { issue in
                        IssueCard(issue: issue, state: state, onSelect: onSelect)
                    }
                }
                .padding(.vertical, 2)
            }
        }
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
