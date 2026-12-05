import Foundation

// Signature is director-provided (task 007). Workers: fill in the body only.

public enum Backoff {
    /// Seconds to wait before restart number `attempt` (1, 2, 3, …): 1, 2, 4, 8, 16, 32, then 60 forever.
    /// An attempt below 1 is treated as 1.
    public static func delay(attempt: Int) -> TimeInterval { fatalError("task 007") }
}
