import Foundation
import LLLCore

// Signatures are director-provided (task 006). Workers: fill in the bodies; do not change
// names, parameters or return types. Private stored properties may be added.

/// One thing that came out of a long-lived `lll watch` child.
public enum WatchOutput: Equatable, Sendable {
    case event(WatchEvent)          // a stdout line that parsed
    case undecodable(String)        // a non-empty stdout line that did not parse
    case status(WatchStatus)        // a stderr line (a JSON diagnostic line is NOT reported as status)
    /// Always the last element, exactly once. code is -1 if the process could not be started.
    case exited(code: Int32, diagnostic: Diagnostic?)
}

/// Owns one `lll watch` child process.
public final class WatchProcess: @unchecked Sendable {
    public let invocation: Invocation

    private let queue = DispatchQueue(label: "WatchProcess")
    private var process: Process?
    private var outBuffer = LineBuffer()
    private var errBuffer = LineBuffer()
    private var outDone = false
    private var errDone = false
    private var exitCode: Int32?
    private var lastDiagnosticLine: String?
    private var finished = false

    public init(_ invocation: Invocation) { self.invocation = invocation }

    /// Starts the child and returns its output. Call once. The stream ends right after `.exited`.
    public func start() -> AsyncStream<WatchOutput> {
        let (stream, continuation) = AsyncStream.makeStream(of: WatchOutput.self)
        queue.async {
            self.outBuffer = LineBuffer()
            self.errBuffer = LineBuffer()
            self.outDone = false
            self.errDone = false
            self.exitCode = nil
            self.lastDiagnosticLine = nil
            self.finished = false

            let process = Process()
            process.executableURL = URL(fileURLWithPath: self.invocation.executable)
            process.arguments = self.invocation.arguments
            process.environment = self.invocation.environment
            process.currentDirectoryURL = URL(fileURLWithPath: self.invocation.workingDirectory)
            let out = Pipe(), err = Pipe()
            process.standardOutput = out
            process.standardError = err
            process.standardInput = FileHandle.nullDevice
            self.process = process

            out.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                self.queue.async { self.handleStdout(data, pipe: out, continuation: continuation) }
            }
            err.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                self.queue.async { self.handleStderr(data, pipe: err, continuation: continuation) }
            }
            process.terminationHandler = { p in
                self.queue.async {
                    self.exitCode = p.terminationStatus
                    self.finishIfComplete(continuation: continuation)
                }
            }

            do { try process.run() } catch {
                out.fileHandleForReading.readabilityHandler = nil
                err.fileHandleForReading.readabilityHandler = nil
                self.process = nil
                continuation.yield(.exited(code: -1, diagnostic: nil))
                continuation.finish()
            }
        }
        return stream
    }

    /// Terminates the child if it is running. Safe to call more than once and before start().
    public func stop() {
        queue.sync {
            if let process = self.process, process.isRunning {
                process.terminate()
            }
        }
    }

    // MARK: - stdout / stderr handling (all on the queue)

    private func handleStdout(_ data: Data, pipe: Pipe, continuation: AsyncStream<WatchOutput>.Continuation) {
        if data.isEmpty {
            pipe.fileHandleForReading.readabilityHandler = nil
            if let line = outBuffer.finish() {
                handleStdoutLine(line, continuation: continuation)
            }
            outDone = true
            finishIfComplete(continuation: continuation)
            return
        }
        for line in outBuffer.append(data) {
            handleStdoutLine(line, continuation: continuation)
        }
    }

    private func handleStdoutLine(_ line: String, continuation: AsyncStream<WatchOutput>.Continuation) {
        if line.isEmpty { return }
        if let event = WatchEvent.parse(line: line) {
            continuation.yield(.event(event))
        } else {
            continuation.yield(.undecodable(line))
        }
    }

    private func handleStderr(_ data: Data, pipe: Pipe, continuation: AsyncStream<WatchOutput>.Continuation) {
        if data.isEmpty {
            pipe.fileHandleForReading.readabilityHandler = nil
            if let line = errBuffer.finish() {
                handleStderrLine(line, continuation: continuation)
            }
            errDone = true
            finishIfComplete(continuation: continuation)
            return
        }
        for line in errBuffer.append(data) {
            handleStderrLine(line, continuation: continuation)
        }
    }

    private func handleStderrLine(_ line: String, continuation: AsyncStream<WatchOutput>.Continuation) {
        if line.isEmpty { return }
        if line.hasPrefix("{"), let _ = Diagnostic.parse(stderr: line) {
            lastDiagnosticLine = line
            return
        }
        continuation.yield(.status(WatchStatus.parse(stderrLine: line)))
    }

    private func finishIfComplete(continuation: AsyncStream<WatchOutput>.Continuation) {
        guard outDone && errDone && exitCode != nil && !finished else { return }
        finished = true
        let diagnostic = lastDiagnosticLine.flatMap { Diagnostic.parse(stderr: $0) }
        continuation.yield(.exited(code: exitCode ?? -1, diagnostic: diagnostic))
        continuation.finish()
    }
}
