# 006: LLLRunner and WatchProcess

Status: accepted · lll issue VIS-9 · review notes at the bottom

## Goal
`LLLClient` can run a one-shot `lll` command and can own a long-lived `lll watch` child, both tested against `fixtures/bin/fake-lll`. Plus two small pure helpers in `LLLCore` (stderr status parsing, line splitting).

## Context the worker needs
- Stubs with `fatalError("task 006")`: `Sources/LLLCore/WatchStatus.swift`, `Sources/LLLClient/LLLRunner.swift`, `Sources/LLLClient/WatchProcess.swift`.
- Director-owned tests: `Tests/LLLCoreTests/AcceptanceWatchStatusTests.swift`, `Tests/LLLClientTests/AcceptanceProcessTests.swift`.
- `fixtures/bin/fake-lll` (read its header comment; run it by hand to see what it prints).
- `docs/ARCHITECTURE.md` section "Process lifecycle"; `docs/DECISIONS.md` D8.

## Priorities (in order)
1. The acceptance tests pass unchanged, and pass 5 times in a row (no flakiness, no leftover processes).
2. No deadlocks, no data races: all mutable state in `WatchProcess` is touched on one serial `DispatchQueue`.
3. Use the recipes in the prompt as given. This task is about getting well-known mechanics right, not design.

## Latitude
Private names, file-private helpers, extra tests in new files.

## APIs to use
`Process` (`executableURL`, `arguments`, `environment`, `currentDirectoryURL`, `run()`, `terminationHandler`, `terminate()`, `isRunning`, `terminationStatus`), `Pipe`, `FileHandle.readabilityHandler`, `FileHandle.availableData`, `FileHandle.readDataToEndOfFile()`, `FileHandle.nullDevice`, `DispatchQueue`, `DispatchGroup`, `withCheckedContinuation`, `AsyncStream.makeStream(of:)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3 4 5; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | tail -40; exit 1; }
  for s in AcceptanceRunner AcceptanceWatchProcess AcceptanceWatchStatus AcceptanceDerived AcceptanceInvocation AcceptanceReducer AcceptanceDecoding; do echo "$out" | grep -Eq "Suite \"?$s\"? passed" || { echo "run $i: suite $s did not pass"; exit 1; }; done
done
echo "$out" | tail -2
sleep 1
if pgrep -f 'fixtures/bin/fake-lll' >/dev/null || pgrep -f 'sleep 600' >/dev/null; then echo "leftover fake-lll or sleep processes"; pgrep -fl 'fake-lll|sleep 600'; exit 1; fi
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/AcceptanceProcessTests.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md"
if ! git diff --quiet task-006-base HEAD -- $protected; then echo "protected files changed since task-006-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources/LLLCore Sources/LLLClient; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|Process\(|URLSession|FileManager|Date\(\)|ProcessInfo' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|URLSession|Thread\.sleep|usleep|sleep\(' Sources/LLLClient; then echo "not allowed in LLLClient"; exit 1; fi
echo GATE-006-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 006 of visua-lll: running the lll CLI from Swift. Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-9.

Then read: tasks/006-runner-watch-process.md; the three stub files (Sources/LLLCore/WatchStatus.swift, Sources/LLLClient/LLLRunner.swift, Sources/LLLClient/WatchProcess.swift: every body says fatalError("task 006")); the two director-owned tests (Tests/LLLCoreTests/AcceptanceWatchStatusTests.swift, Tests/LLLClientTests/AcceptanceProcessTests.swift); and the header comment of fixtures/bin/fake-lll, the script that stands in for lll in tests. Run the fake once by hand to see it:
  fixtures/bin/fake-lll team list --json; FAKE_LLL_WATCH_EXIT=1:network_error fixtures/bin/fake-lll watch --json 2>&1 >/dev/null
You may not edit acceptance tests, TestSupport.swift, anything under fixtures/, or the public names and signatures in the stubs. Replace the fatalError bodies; add private stored properties and helpers as needed.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

What matters most, in order:
1. The acceptance tests pass unchanged, five times in a row, and leave no child processes behind.
2. No deadlocks and no data races.
3. Use the recipes below as given. They are the standard way; do not invent alternatives (no polling, no sleeps, no threads of your own, no `FileHandle.bytes`, no Combine).

Part A (pure, LLLCore/WatchStatus.swift)
- WatchStatus.parse(stderrLine:): trim whitespace, then by prefix:
    "watch: ready"                              -> .ready
    "watch: cursor "                            -> .cursor(rest of line, trimmed)
    "realtime: lll server stream lost"          -> .reconnecting
    "realtime: reconnect failed: "              -> .reconnectFailed(rest of line)
    "realtime: reconnected"                     -> .reconnected
    "realtime: the server rejected this token"  -> .tokenRejected
    anything else                               -> .other(the trimmed line)
- LineBuffer: keep a private `Data`. append: add the chunk; while the buffer contains a newline byte (0x0A), cut off the bytes before it, drop the newline, drop one trailing 0x0D if present, and turn the bytes into a String with `String(decoding: bytes, as: UTF8.self)`. Split on BYTES, not on Strings, so a multi-byte character cut across two chunks survives. finish: if the buffer is non-empty return it as a String and clear it, else nil.

Part B (LLLClient/LLLRunner.swift) recipe:

    public static func run(_ invocation: Invocation) async -> RunResult {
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
                process.standardInput = FileHandle.nullDevice
                do { try process.run() } catch {
                    continuation.resume(returning: RunResult(exitCode: -1, stdout: Data(), stderr: "\(error)"))
                    return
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

Resume the continuation exactly once on every path.

Part C (LLLClient/WatchProcess.swift) design:
- Private stored properties: `let queue = DispatchQueue(label: "WatchProcess")` (serial), `var process: Process?`, and whatever small state you need. EVERY read or write of mutable state happens inside `queue.sync { }` or `queue.async { }`. That is the whole concurrency story; there are no actors and no locks.
- start():
    let (stream, continuation) = AsyncStream.makeStream(of: WatchOutput.self)
    Configure a Process exactly as in Part B (two Pipes, stdin = nullDevice).
    State kept on the queue: outBuffer and errBuffer (LineBuffer), outDone, errDone (Bool), exitCode (Int32?), lastDiagnosticLine (String?), finished (Bool).
    stdout: `out.fileHandleForReading.readabilityHandler = { handle in let data = handle.availableData; queue.async { … } }`
        data empty means end of file: set the handler to nil, flush `finish()` as a last line, set outDone, call finishIfComplete().
        otherwise for each line from outBuffer.append(data): skip empty lines; `WatchEvent.parse(line:)` gives .event, else .undecodable(line).
    stderr: the same shape with errBuffer. For each non-empty line: if it starts with "{" and `Diagnostic.parse(stderr: line)` is not nil, remember it in lastDiagnosticLine and do NOT yield it; otherwise yield .status(WatchStatus.parse(stderrLine: line)).
    process.terminationHandler = { p in queue.async { exitCode = p.terminationStatus; finishIfComplete() } }
    finishIfComplete(): when outDone && errDone && exitCode != nil && !finished: set finished, yield .exited(code:diagnostic:) with the diagnostic parsed from lastDiagnosticLine (nil if none), then continuation.finish(). Waiting for all three guarantees every line is delivered before .exited.
    `try process.run()`; if it throws: yield .exited(code: -1, diagnostic: nil), finish, and do not keep the process.
    Set readabilityHandler and terminationHandler BEFORE calling run().
    Read `handle.availableData` inside the handler itself (not inside queue.async), then hop to the queue with the data.
- stop(): on the queue, if the process exists and `isRunning`, call `terminate()`. Nothing else: the handlers above then see end-of-file and the termination and finish the stream normally. Calling stop() twice or before start() does nothing.
- Do not rely on any order between stdout and stderr lines; they are separate pipes.

Your call (decide and move on): private names and helpers; extra tests of your own in NEW files.

Not in this task: BoardSession, snapshot logic, backoff, discovery, the app. Ideas go under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-9; run the fake by hand as shown above.
2. Part A. `swift test --filter AcceptanceWatchStatus`. Commit when green.
3. Part B. `swift test --filter AcceptanceRunner`. Commit when green.
4. Part C. `swift test --filter AcceptanceWatchProcess`. Commit when green. If a test hangs, it stops by itself after one minute; do not wait longer, read which test it was and re-check the three completion conditions (outDone, errDone, exitCode) for that path.
5. `scripts/gate.sh 006` (it runs the whole suite five times and checks for leftover processes) must end with GATE-006-PASSED. Then finish as PROTOCOL.md says.

If a failure survives two attempts, ask the director with the test name and the exact output.
```

## Review notes (director)
- 2026-12-05: accepted at 152aab8. Gate passed first run (suite x5, no leftover processes), about two minutes of worker time, no questions. Giving the recipes verbatim worked: the worker used them as written.
- Worker's own caveat, kept: nothing tests a watch child flooding stderr alone. Low risk (readabilityHandler drains both pipes).
