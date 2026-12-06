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
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .failure(.notAFolder)
        }
        let urlResult = await LLLRunner.run(builder.configGet(key: "url", in: folder))
        if urlResult.exitCode != 0 {
            return .failure(.lllFailed(exitCode: urlResult.exitCode, reason: urlResult.diagnostic?.reason))
        }
        let url = String(decoding: urlResult.stdout, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let teamResult = await LLLRunner.run(builder.configGet(key: "team", in: folder))
        if teamResult.exitCode != 0 {
            if teamResult.exitCode == 1 {
                return .failure(.noTeam)
            }
            return .failure(.lllFailed(exitCode: teamResult.exitCode, reason: teamResult.diagnostic?.reason))
        }
        let team = String(decoding: teamResult.stdout, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if url.isEmpty || team.isEmpty {
            return .failure(.lllFailed(exitCode: 0, reason: nil))
        }
        return .success(BoardRef(apiURL: url, teamKey: team))
    }
}
