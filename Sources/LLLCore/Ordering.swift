import Foundation

// Signatures are director-provided (task 014). Workers: fill in the bodies only.

/// Sidebar order. `automatic` is the computed order (waiting first, then activity, then name).
/// When `manual` is empty the result is `automatic`. Otherwise: the ids of `manual` that are present
/// in `automatic`, in manual order, followed by the remaining `automatic` ids in their automatic order.
public func orderBoards(automatic: [String], manual: [String]) -> [String] { fatalError("task 014") }

/// Moves `id` one step up (-1) or down (+1) within `current`. Returns the new full order
/// (to be stored as the manual order). Unknown id or a move past either end: `current` unchanged.
public func moving(_ id: String, by step: Int, in current: [String]) -> [String] { fatalError("task 014") }
