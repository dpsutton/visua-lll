import Foundation
import Observation
import LLLCore

/// The outcome of one hook run.
public enum HookOutcome: Equatable, Sendable {
    case ok(actions: Int)
    case failed(exitCode: Int32, stderr: String)   // non-zero exit; stderr = its last 500 characters, trimmed
    case timedOut
    case couldNotStart(String)                     // Process.run() threw
}

/// A hook's file name in the hooks directory, with its counters.
public struct HookStatus: Equatable, Sendable, Identifiable {
    public var name: String
    public var path: String
    public var runs: Int
    public var failures: Int       // failed + timedOut + couldNotStart
    public var lastRun: Date?
    public var lastOutcome: HookOutcome?
    public var id: String { path }

    public init(name: String, path: String, runs: Int = 0, failures: Int = 0,
                lastRun: Date? = nil, lastOutcome: HookOutcome? = nil) {
        self.name = name
        self.path = path
        self.runs = runs
        self.failures = failures
        self.lastRun = lastRun
        self.lastOutcome = lastOutcome
    }
}

/// The raw result of one hook process. Never throws, never blocks the caller's thread.
public struct HookRunResult: Equatable, Sendable {
    public var exitCode: Int32   // -1 when the process could not be started at all
    public var stdout: String    // the first 64 KiB only
    public var stderr: String    // the last 500 characters only
    public var timedOut: Bool

    public init(exitCode: Int32, stdout: String, stderr: String, timedOut: Bool) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
        self.timedOut = timedOut
    }
}

/// A thread-safe box for the timeout flag: the asyncAfter killer and the reader run on
/// different queues.
private final class TimeoutBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _timedOut = false
    var timedOut: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _timedOut }
        set { lock.lock(); _timedOut = newValue; lock.unlock() }
    }
}

/// Runs a hook executable once with `input` on stdin.
public enum HookProcess {
    /// SIGPIPE ignored once, before the first process: a hook that exits without reading
    /// stdin makes our write fail with EPIPE, which by default kills the whole app.
    private static let ignoreSIGPIPE: Void = { signal(SIGPIPE, SIG_IGN) }()

    /// Runs one executable with `input` on stdin and SIGKILLs it after `timeout` seconds.
    /// Never throws, never blocks the caller's thread (same shape as LLLRunner.run(_:input:)).
    public static func run(path: String, input: Data, environment: [String: String],
                           timeout: TimeInterval) async -> HookRunResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                _ = HookProcess.ignoreSIGPIPE
                let process = Process()
                process.executableURL = URL(fileURLWithPath: path)
                process.arguments = []
                process.environment = environment
                // A hook lives in the hooks directory, so its working directory is its parent.
                process.currentDirectoryURL = URL(fileURLWithPath: path).deletingLastPathComponent()
                let out = Pipe(), err = Pipe(), stdin = Pipe()
                process.standardOutput = out
                process.standardError = err
                process.standardInput = stdin
                let timedOut = TimeoutBox()
                do { try process.run() } catch {
                    continuation.resume(returning: HookRunResult(exitCode: -1, stdout: "",
                                                                 stderr: "\(error)", timedOut: false))
                    return
                }
                // Ignore the write error (EPIPE when the hook exits without reading stdin).
                try? stdin.fileHandleForWriting.write(contentsOf: input)
                stdin.fileHandleForWriting.closeFile()
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                    if process.isRunning {
                        timedOut.timedOut = true
                        kill(process.processIdentifier, SIGKILL)
                    }
                }
                // Read both pipes to the end on background queues, then wait for the child.
                // (Waiting only for the child first would deadlock the reader below; waiting
                // for the pipes first would strand a killed hook whose grandchildren hold them.)
                var outData = Data(), errData = Data()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global().async {
                    outData = out.fileHandleForReading.readDataToEndOfFile()
                    group.leave()
                }
                group.enter()
                DispatchQueue.global().async {
                    errData = err.fileHandleForReading.readDataToEndOfFile()
                    group.leave()
                }
                process.waitUntilExit()
                if !timedOut.timedOut {
                    group.wait()
                }
                let stdout = String(decoding: outData.prefix(65536), as: UTF8.self)
                let stderr = String(decoding: errData, as: UTF8.self)
                let capped = String(stderr.suffix(500)).trimmingCharacters(in: .whitespacesAndNewlines)
                continuation.resume(returning: HookRunResult(
                    exitCode: process.terminationStatus,
                    stdout: stdout,
                    stderr: capped,
                    timedOut: timedOut.timedOut))
            }
        }
    }
}

@MainActor
@Observable
public final class HookRunner {
    public let directory: URL
    public private(set) var hooks: [HookStatus] = []
    public var isActive: Bool { !hooks.isEmpty }
    /// The app sets this once; called on the main actor with the actions one hook run produced.
    public var onActions: (@MainActor ([RuleAction]) -> Void)?

    private let environment: [String: String]
    private let timeout: TimeInterval
    private let maxConcurrent: Int

    private struct Job: Sendable {
        let name: String
        let path: String
        let envelope: HookEnvelope
    }

    private var queue: [Job] = []
    /// Jobs queued or in flight.
    private var pending = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var drainTask: Task<Void, Never>? = nil

    public init(directory: URL, environment: [String: String],
                timeout: TimeInterval = 10, maxConcurrent: Int = 4) {
        self.directory = directory
        self.environment = environment
        self.timeout = timeout
        self.maxConcurrent = max(1, maxConcurrent)
    }

    /// Lists the executables in `directory`: regular files (check the type: `isExecutableFile` is also
    /// true for directories), name not starting with ".", user-executable bit set (FileManager.isExecutableFile(atPath:)).
    /// A missing directory gives [] and is NOT created. Statuses of hooks still present are kept;
    /// vanished hooks are dropped.
    public func rescan() {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            hooks = []
            return
        }
        var found: [HookStatus] = []
        for item in items {
            var isDirectory = ObjCBool(false)
            guard fm.fileExists(atPath: item.path, isDirectory: &isDirectory), !isDirectory.boolValue else { continue }
            let name = item.lastPathComponent
            guard !name.hasPrefix(".") else { continue }
            guard fm.isExecutableFile(atPath: item.path) else { continue }
            if let existing = hooks.first(where: { $0.path == item.path }) {
                var kept = existing
                kept.name = name
                found.append(kept)
            } else {
                found.append(HookStatus(name: name, path: item.path))
            }
        }
        found.sort { $0.name < $1.name }
        hooks = found
    }

    /// Queues one job per (hook, envelope) and returns at once. Nothing happens when `hooks` is empty.
    /// Queue cap 1000 jobs: beyond it the oldest are dropped (hooks are best-effort).
    public func dispatch(_ envelopes: [HookEnvelope]) {
        let hooksSnapshot = hooks
        guard !hooksSnapshot.isEmpty, !envelopes.isEmpty else { return }
        let newCount = envelopes.count * hooksSnapshot.count
        for envelope in envelopes {
            for hook in hooksSnapshot {
                queue.append(Job(name: hook.name, path: hook.path, envelope: envelope))
            }
        }
        if queue.count > 1000 {
            let overflow = queue.count - 1000
            queue.removeFirst(overflow)
            pending -= overflow
        }
        pending += newCount
        startDrain()
    }

    /// Returns when every queued job has finished (for tests and quit).
    public func drain() async {
        startDrain()
        while pending > 0 {
            await withCheckedContinuation { continuation in
                waiters.append(continuation)
            }
        }
    }

    // MARK: - private

    private func startDrain() {
        guard drainTask == nil else { return }
        drainTask = Task { await self.runDrain() }
    }

    /// FIFO batches of at most `maxConcurrent` jobs, at most one job per hook, in queue order.
    private func takeBatch() -> [Job] {
        var batch: [Job] = []
        var keep: [Job] = []
        var used = Set<String>()
        for job in queue {
            if batch.count < maxConcurrent && !used.contains(job.path) {
                batch.append(job)
                used.insert(job.path)
            } else {
                keep.append(job)
            }
        }
        queue = keep
        return batch
    }

    private func runDrain() async {
        while !queue.isEmpty {
            let batch = takeBatch()
            let baseEnvironment = environment
            let timeout = self.timeout
            await withTaskGroup(of: (Job, HookRunResult).self) { group in
                for job in batch {
                    group.addTask {
                        var env = baseEnvironment
                        env["VISUA_LLL_BOARD"] = job.envelope.board
                        env["VISUA_LLL_TEAM"] = job.envelope.team
                        env["VISUA_LLL_KIND"] = job.envelope.kind
                        let input = Data((job.envelope.encodedLine() + "\n").utf8)
                        let result = await HookProcess.run(path: job.path, input: input,
                                                            environment: env, timeout: timeout)
                        return (job, result)
                    }
                }
                for await (job, result) in group {
                    finishJob(job, result)
                }
            }
        }
        drainTask = nil
    }

    private func finishJob(_ job: Job, _ result: HookRunResult) {
        pending -= 1
        if pending == 0 {
            let ws = waiters
            waiters = []
            for w in ws { w.resume() }
        }
        guard let index = hooks.firstIndex(where: { $0.path == job.path }) else { return }
        var status = hooks[index]
        status.runs += 1
        status.lastRun = Date()
        if result.timedOut {
            status.failures += 1
            status.lastOutcome = .timedOut
        } else if result.exitCode == -1 {
            status.failures += 1
            status.lastOutcome = .couldNotStart(result.stderr)
        } else if result.exitCode != 0 {
            status.failures += 1
            status.lastOutcome = .failed(exitCode: result.exitCode, stderr: result.stderr)
        } else {
            let actions = parseHookOutput(result.stdout, board: job.envelope.name)
            status.lastOutcome = .ok(actions: actions.count)
            if !actions.isEmpty {
                onActions?(actions)
            }
        }
        hooks[index] = status
    }
}
