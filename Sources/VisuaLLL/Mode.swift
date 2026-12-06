import Foundation

/// The full-detail modes of the window. One mode for the whole window,
/// not per board.
enum Mode: String, CaseIterable, Identifiable {
    case board
    case attention
    case activity
    case graph

    var id: String { rawValue }

    var label: String {
        switch self {
        case .board: return "Board"
        case .attention: return "Attention"
        case .activity: return "Activity"
        case .graph: return "Graph"
        }
    }
}
