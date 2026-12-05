import Foundation
import LLLCore

// Signatures are director-provided (task 013). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// Turns a project folder into a board by asking the CLI, never by parsing `.lll.toml` ourselves.
public enum FolderBoards {
    /// Runs `builder.configGet(key: "url", in: folder)` then `configGet(key: "team", in: folder)`.
    /// Values are stdout trimmed of whitespace and newlines.
    /// - not a directory (FileManager) -> `.notAFolder`, without running anything
    /// - `team` exits 1 -> `.noTeam`
    /// - any other non-zero exit of either command -> `.lllFailed(exitCode:, reason: diagnostic?.reason)`
    /// - an empty url or team on exit 0 -> `.lllFailed(exitCode: 0, reason: nil)`
    public static func resolve(folder: String, builder: LLLCommandBuilder) async -> Result<BoardRef, FolderBoardFailure> {
        fatalError("task 013")
    }
}
