# 007: BoardClient and BoardSession

Status: accepted · lll issue VIS-10 · review notes at the bottom

## Goal
One object that keeps a board live: it owns the watch child, takes snapshots, refetches issues named by events, and restarts the watch with backoff. Plus the stateless one-shot reads the views need. After this task the whole data path works end to end against the fake `lll`.

## Context the worker needs
- Stubs with `fatalError("task 007")`: `Sources/LLLCore/Backoff.swift`, `Sources/LLLClient/BoardClient.swift`, `Sources/LLLClient/BoardSession.swift`.
- Director-owned test: `Tests/LLLClientTests/AcceptanceSessionTests.swift`.
- Existing pieces to use, not rewrite: `LLLRunner.run`, `WatchProcess`, `LLLCommandBuilder`, `reduce`, `plan`, `LLLJSON.decode`.
- `docs/ARCHITECTURE.md` sections "Data flow per board" and "Process lifecycle"; `docs/DECISIONS.md` D4, D8. Where this brief and those documents differ, this brief wins (it is simpler: refetches run one at a time, and every restart takes a fresh snapshot).
- `fixtures/bin/fake-lll` header comment.

## Priorities (in order)
1. The acceptance tests pass unchanged, five times in a row, with no leftover processes.
2. One simple loop on the main actor. No locks, no extra queues, no detached tasks, no timers.
3. Follow the design in the prompt. It is deliberately the simplest thing that is correct.

## Latitude
Private names and helpers, how you split private methods, extra tests in new files.

## APIs to use
`@MainActor`, `Task { }` (inherits the main actor), `Task.sleep(nanoseconds:)`, `Task.isCancelled`, `task.cancel()`, `for await` over `AsyncStream`, `Result`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3 4 5; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
  for s in AcceptanceBoardClient AcceptanceBoardSession AcceptanceRunner AcceptanceWatchProcess AcceptanceWatchStatus AcceptanceDerived AcceptanceInvocation AcceptanceReducer AcceptanceDecoding; do echo "$out" | grep -Eq "Suite \"?$s\"? passed" || { echo "run $i: suite $s did not pass"; exit 1; }; done
done
echo "$out" | tail -2
sleep 1
if pgrep -f 'fixtures/bin/fake-lll' >/dev/null; then echo "leftover fake-lll processes"; pgrep -fl 'fake-lll'; exit 1; fi
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md"
if ! git diff --quiet task-007-base HEAD -- $protected; then echo "protected files changed since task-007-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources/LLLCore Sources/LLLClient; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|Process\(|URLSession|FileManager|Date\(\)|ProcessInfo' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|URLSession|Thread\.sleep|usleep|Task\.detached|NSLock|Timer' Sources/LLLClient; then echo "not allowed in LLLClient"; exit 1; fi
echo GATE-007-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 007 of visua-lll: BoardClient (one-shot reads) and BoardSession (keeps one board live). Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-10.

Then read: tasks/007-board-session.md; the three stub files (Sources/LLLCore/Backoff.swift, Sources/LLLClient/BoardClient.swift, Sources/LLLClient/BoardSession.swift); the director-owned test Tests/LLLClientTests/AcceptanceSessionTests.swift; and skim the code you will call: Sources/LLLClient/LLLRunner.swift, Sources/LLLClient/WatchProcess.swift, Sources/LLLCore/Invocation.swift, Sources/LLLCore/BoardReducer.swift. You may not edit acceptance tests, TestSupport.swift, anything under fixtures/, or the public names and signatures in the stubs. Replace the fatalError bodies; add private stored properties (mark them @ObservationIgnored in BoardSession) and private methods.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

What matters most, in order:
1. The acceptance tests pass unchanged, five times in a row, with no child processes left behind.
2. One simple loop on the main actor. No locks, no DispatchQueue, no Task.detached, no timers.
3. Follow the design below. It is the simplest correct design; do not add features (no jitter, no persistence, no parallel refetch).

Part A: Backoff.delay(attempt:) in LLLCore. attempt below 1 counts as 1; result is min(60, 2^(attempt-1)) seconds: 1, 2, 4, 8, 16, 32, 60, 60, …

Part B: BoardClient. Each function builds an Invocation with `builder` and awaits `LLLRunner.run`. Shared private helper: if `exitCode != 0` return `.failure(CommandFailure(exitCode: result.exitCode, diagnostic: result.diagnostic))`; otherwise decode stdout with `LLLJSON.decode`; a decode error is `.failure(CommandFailure(exitCode: 0, diagnostic: nil))`.
- allIssues: `builder.issueList(board, page: n)` for n = 1, 2, …; decode `ListEnvelope<Issue>`; append items; stop when `env.items.isEmpty || env.page >= env.totalPages`; any failure returns that failure.
- members: `builder.memberList(apiURL: board.apiURL)` -> `ListEnvelope<Member>` items.
- whoami: `builder.whoami(apiURL: board.apiURL)` -> `Identity`.
- issueDetail(key:): `builder.issueView(board, key:)`; exit code 3 is `.success(nil)`; exit 0 decodes `IssueDetail`; anything else is the failure.
- search: `builder.search(board, text:)` -> `ListEnvelope<SearchHit>` items.
- docBody: `builder.docRaw(board, slug:)`; on exit 0 the body is `String(decoding: stdout, as: UTF8.self)`.

Part C: BoardSession. Everything is @MainActor, so plain `var`s are safe and there is no shared-state problem to solve.

Private state (all @ObservationIgnored): `loopTask: Task<Void, Never>?`, `watch: WatchProcess?`, `pending: Set<String>` (issue keys waiting for a refetch), `flushTask: Task<Void, Never>?`.

start(): if loopTask is not nil, return. Otherwise `loopTask = Task { await self.runLoop() }`.
stop(): cancel loopTask and flushTask and set both to nil; `watch?.stop()`; `watch = nil`; clear pending. Do not change `state`.
retry(): `stop()` then `start()`.

runLoop():
    var attempt = 0
    while !Task.isCancelled {
        let passedCursor = state.lastCursor
        let w = WatchProcess(builder.watch(board, after: passedCursor)); watch = w
        var exit: (code: Int32, diagnostic: Diagnostic?) = (-1, nil)
        var snapshotDone = false          // per round
        var early: Set<String> = []       // keys from events that arrived before this round's snapshot
        for await output in w.start() {
            if Task.isCancelled { break }
            switch output {
            case .status(.ready):
                // Take the snapshot while the watch is already running. Outputs that arrive meanwhile
                // simply wait in the AsyncStream, so nothing is missed (the no-gap start).
                if await takeSnapshot() {
                    attempt = 0; snapshotDone = true
                    apply(.connection(.live))
                    if !early.isEmpty { pending.formUnion(early); early.removeAll(); scheduleFlush() }
                }
                else { w.stop() }   // snapshot failed: end this watch; the exit handling below backs off
            case .status(.reconnecting), .status(.reconnectFailed):
                apply(.connection(.reconnecting))
            case .status(.reconnected):
                apply(.connection(.live))
            case .status:
                break
            case .event(let event):
                apply(.activity(event))
                for effect in plan(event) {
                    switch effect {
                    case .remove(let id): apply(.issueRemoved(id: id))
                    case .refetch(let key):
                        if snapshotDone { pending.insert(key); scheduleFlush() } else { early.insert(key) }
                    }
                }
            case .undecodable:
                break
            case .exited(let code, let diagnostic):
                exit = (code, diagnostic)
            }
        }
        if Task.isCancelled { break }
        // The watch child is gone. Decide what next.
        if exit.code == 6 || exit.diagnostic?.reason == "not_authenticated" {
            apply(.connection(.needsLogin))
            loopTask = nil
            return                      // no automatic retry; retry() starts again
        }
        if passedCursor != nil && (exit.code == 2 || (exit.code == 1 && exit.diagnostic?.reason == "error")) {
            state.lastCursor = nil      // the server refused our cursor: start fresh next time
        }
        if snapshotFailure != nil { apply(.connection(.offline(snapshotFailure))) } else { apply(.connection(.offline(exit.diagnostic))) }
        attempt += 1
        try? await Task.sleep(nanoseconds: UInt64(retryDelay(attempt) * 1_000_000_000))
    }

where `apply(_ event: BoardEvent)` is `state = reduce(state, event)`, and `snapshotFailure` is a private `Diagnostic?` you set in takeSnapshot() when it fails and clear at the top of each loop round. (A failed snapshot stops the watch, whose exit then has no diagnostic of its own; reporting the snapshot's diagnostic is more useful.)

takeSnapshot() async -> Bool: `let issues = await client.allIssues()`; on failure remember its diagnostic in snapshotFailure and return false. Then members and whoami: if either fails, use an empty list / nil rather than failing the snapshot. `apply(.snapshot(issues:members:me:))`; return true. If `Task.isCancelled` after any await, return false without applying.

scheduleFlush(): if flushTask is not nil, return. Otherwise
    flushTask = Task {
        try? await Task.sleep(nanoseconds: UInt64(coalesce * 1_000_000_000))
        while !Task.isCancelled, !pending.isEmpty {
            let keys = pending; pending.removeAll()
            if keys.count > 20 { _ = await takeSnapshot(); continue }
            for key in keys.sorted() {
                if Task.isCancelled { break }
                switch await client.issueDetail(key: key) {
                case .success(let detail?): apply(.issueFetched(detail.issue))
                case .success(nil): apply(.issueGone(key: key))
                case .failure: break      // leave it; if the server is down the watch will exit and we resnapshot
                }
            }
        }
        flushTask = nil
    }
Keys that arrive while a flush is running are picked up by the same while loop, so refetches never overlap and never apply out of order.

Why `early`: stdout (events) and stderr (the "watch: ready" line) are separate pipes, so events can reach you BEFORE `.status(.ready)`. A refetch applied before the snapshot would be wiped out when the snapshot replaces all issues. So until this round's snapshot is done, event keys are only remembered, and they are refetched right after the snapshot. The activity feed is updated either way.

Notes that prevent the usual mistakes:
- `Task { }` created inside a @MainActor method runs on the main actor; do not write `Task.detached` and do not add `@MainActor in` everywhere.
- After every `await`, the world may have changed: check `Task.isCancelled` before applying results.
- stop() must leave no child process: `watch?.stop()` terminates it. The loop then sees the stream end, finds `Task.isCancelled`, and returns.
- `state` is `public private(set)`: you may assign it inside the class (including `state.lastCursor = nil`).

Your call (decide and move on): private names, how you split private methods, extra tests in NEW files.

Not in this task: discovery, the app, UI, persistence, notifications. Ideas go under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-10.
2. Part A and Part B. `swift test --filter AcceptanceBoardClient`. Commit when green.
3. Part C: start, stop, runLoop, takeSnapshot, without refetching (ignore `.refetch` for now). `swift build`. Commit.
4. Add scheduleFlush. `swift test --filter AcceptanceBoardSession`. Fix failures one at a time; a failing wait prints "timed out waiting for: …". Commit when green.
5. `scripts/gate.sh 007` (whole suite five times, leftover-process check) must end with GATE-007-PASSED. Then finish as PROTOCOL.md says.

If a failure survives two attempts, ask the director with the test name and the exact output.
```

## Review notes (director)
- 2026-12-05: accepted at 15d203a. Gate passed first run (suite x5), about two minutes of worker time, no questions. The worker followed the given loop and added one defensive generation counter so a stale flush task cannot clobber a new one after retry.
- Director caught a pipe-ordering race while writing the test (events can arrive before the ready line) and amended the brief before launch.
- Not yet proven: behaviour against the real lll CLI. Task 008's probe does that.
