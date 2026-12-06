import Foundation
import LLLCore

// Signatures are director-provided (task 006). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// The outcome of one finished `lll` command.
public struct RunResult: Equatable, Sendable {
    /// The process exit code; -1 when the process could not be started at all.
    public var exitCode: Int32
    public var stdout: Data
    public var stderr: String
    public init(exitCode: Int32, stdout: Data, stderr: String) {
        self.exitCode = exitCode; self.stdout = stdout; self.stderr = stderr
    }
    /// The `--json-errors` diagnostic from the last stderr line, if any.
    public var diagnostic: Diagnostic? { Diagnostic.parse(stderr: stderr) }
}

public enum LLLRunner {
    /// Task 013: like `run(_:)`, but `input` is written to the child's stdin (a `Pipe`; write with
    /// `fileHandleForWriting.write(contentsOf:)` right after `process.run()`, then `closeFile()` so the
    /// child sees end of input). Used for `lll login --token -`. Same guarantees as `run(_:)`.
    public static func run(_ invocation: Invocation, input: Data) async -> RunResult {
        await runProcess(invocation, input: input)
    }

    /// Runs the command to completion. Never throws and never blocks the caller's thread:
    /// a launch failure is reported as exitCode -1 with the error text in `stderr`.
    public static func run(_ invocation: Invocation) async -> RunResult {
        await runProcess(invocation, input: nil)
    }

    private static func runProcess(_ invocation: Invocation, input: Data?) async -> RunResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: invocation.executable)
                process.arguments = invocation.arguments
                process.environment = invocation.environment
                process.currentDirectoryURL = URL(fileURLWithPath: invocation.workingDirectory)
                let out = Pipe(), err = Pipe()
                process.standardOutput = out
                process.standardError = err
                var stdinPipe: Pipe? = nil
                if let input {
                    let stdin = Pipe()
                    process.standardInput = stdin
                    stdinPipe = stdin
                    do { try process.run() } catch {
                        stdinPipe = nil
                        continuation.resume(returning: RunResult(exitCode: -1, stdout: Data(), stderr: "\(error)"))
                        return
                    }
                    do { try stdinPipe!.fileHandleForWriting.write(contentsOf: input) } catch {}
                    try? stdinPipe!.fileHandleForWriting.closeFile()
                } else {
                    process.standardInput = FileHandle.nullDevice
                    do { try process.run() } catch {
                        continuation.resume(returning: RunResult(exitCode: -1, stdout: Data(), stderr: "\(error)"))
                        return
                    }
                }
                // Read BOTH pipes to the end at the same time, then wait. Waiting first deadlocks
                // once a pipe's 64 KB buffer fills.
                var errData = Data()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global().async { errData = err.fileHandleForReading.readDataToEndOfFile(); group.leave() }
                let outData = out.fileHandleForReading.readDataToEndOfFile()
                group.wait()
                process.waitUntilExit()
                continuation.resume(returning: RunResult(exitCode: process.terminationStatus, stdout: outData, stderr: String(decoding: errData, as: UTF8.self)))
            }
        }
    }
}
