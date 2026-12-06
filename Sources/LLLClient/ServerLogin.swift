import Foundation
import LLLCore

// Signatures are director-provided (task 013). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// Logs a separate lll config home in to one server with a pasted token (decision D12).
/// The CLI stores the token; the app only passes it through stdin and forgets it.
public enum ServerLogin {
    /// Creates `configHome` (with intermediate directories), then runs
    /// `builder.with(configHome: configHome).login(url: url)` with `token` (trimmed, plus "\n") on stdin
    /// via `LLLRunner.run(_:input:)`. Exit 0 -> nil. Otherwise the `CommandFailure` (exit code and
    /// diagnostic); known codes: 6 not_authenticated, 1 network_error, 2 usage. A failed login writes
    /// nothing, so the caller may delete the folder again.
    public static func login(url: String, token: String, configHome: String, builder: LLLCommandBuilder) async -> CommandFailure? {
        try? FileManager.default.createDirectory(at: URL(fileURLWithPath: configHome), withIntermediateDirectories: true)
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let input = Data((trimmed + "\n").utf8)
        let result = await LLLRunner.run(builder.with(configHome: configHome).login(url: url), input: input)
        if result.exitCode == 0 {
            return nil
        }
        return CommandFailure(exitCode: result.exitCode, diagnostic: result.diagnostic)
    }
}
