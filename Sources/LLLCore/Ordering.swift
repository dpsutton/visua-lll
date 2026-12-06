import Foundation

// Signatures are director-provided (task 014). Workers: fill in the bodies only.

/// Sidebar order. `automatic` is the computed order (waiting first, then activity, then name).
/// When `manual` is empty the result is `automatic`. Otherwise: the ids of `manual` that are present
/// in `automatic`, in manual order, followed by the remaining `automatic` ids in their automatic order.
public func orderBoards(automatic: [String], manual: [String]) -> [String] {
    guard !manual.isEmpty else { return automatic }
    let automaticSet = Set(automatic)
    let manualPresent = manual.filter { automaticSet.contains($0) }
    let manualSet = Set(manualPresent)
    return manualPresent + automatic.filter { !manualSet.contains($0) }
}

/// Moves `id` one step up (-1) or down (+1) within `current`. Returns the new full order
/// (to be stored as the manual order). Unknown id or a move past either end: `current` unchanged.
public func moving(_ id: String, by step: Int, in current: [String]) -> [String] {
    guard let index = current.firstIndex(of: id) else { return current }
    let target = index + step
    guard target >= 0 && target < current.count else { return current }
    var result = current
    result.insert(result.remove(at: index), at: target)
    return result
}
