# 027: hooks (executables fed events as JSON)

Status: accepted · lll issue VIS-24 · decision D13 · review notes at the bottom

## Goal
A person drops an executable (any language; shell, Python, Lua, a compiled binary) into `~/.config/visua-lll/hooks/`. From then on the app runs it once per board event, raw lll watch events and derived events alike, with one JSON object on stdin. The hook may answer with JSON lines asking the app to notify, play the sound or bounce the Dock; the app performs them through the existing `RuleActions`. Nothing is on until a file exists there. Settings shows the active hooks with their last status. A broken hook is reported, never fatal. Read-only toward lll, as always.

## Design (follow it; details are your call)

**LLLCore (pure), new file `Hooks.swift`** (the envelope and the reply parser; no IO):
```swift
public struct HookEnvelope: Equatable, Sendable {
    public enum Payload: Equatable, Sendable { case watch(WatchEvent); case derived(DerivedEvent) }
    public var board: String      // BoardRef.id, e.g. "http://a:1#VIS"
    public var team: String       // BoardRef.teamKey
    public var name: String       // the board's display name (Workbench.Entry.name)
    public var payload: Payload
    public init(board: String, team: String, name: String, payload: Payload)
    public var kind: String       // "watch" or "derived"
    /// One line of JSON (no newline inside), keys sorted. See "Envelope" below.
    public func encodedLine() -> String
}
/// Watch events in `after.activity` whose cursor is not in `before.activity`, oldest first
/// (activity is newest-first, so this reverses). Never looks at anything else.
public func newWatchEvents(before: BoardState, after: BoardState) -> [WatchEvent]
/// `newWatchEvents` as `.watch` envelopes, then `derived` in the given order, all with board/team/name.
public func hookEnvelopes(board: String, team: String, name: String,
                          before: BoardState, after: BoardState, derived: [DerivedEvent]) -> [HookEnvelope]
/// A hook's stdout -> actions. See "Reply lines" below.
public func parseHookOutput(_ stdout: String, board: String) -> [RuleAction]
```
`JSONValue` and `Change` gain `Encodable` conformances (JSONValue: switch on the case; Change: `from`/`to`). Use `JSONEncoder` with `outputFormatting = [.sortedKeys, .withoutEscapingSlashes]` so the line is deterministic. Dates are written with `ISO8601DateFormatter` using `[.withInternetDateTime, .withFractionalSeconds]` (e.g. `2026-01-02T12:00:00.000Z`); nil dates become JSON null.

**Envelope** (what a hook reads on stdin, exactly one object, then end of input):
```json
{"v":1,"board":"http://a:1#VIS","team":"VIS","name":"VIS","kind":"watch",
 "event":{"cursor":"c3","topic":"issues","action":"update","key":"VIS-1","author":"u1","author_name":"Dan",
          "author_kind":"person","agent":"","seq":3,"created":"2026-01-02T12:00:00.000Z",
          "changes":{"state":{"from":"todo","to":"in-progress"}},"record_id":null}}
{"v":1,"board":"http://a:1#VIS","team":"VIS","name":"VIS","kind":"derived",
 "event":{"type":"startedWaitingForMe","key":"VIS-1","title":"one"}}
```
(Shown wrapped; the real thing is one line.) `event` for `kind: "watch"` has exactly the `WatchEvent` fields with lll's snake_case names: cursor, topic, action, key, author, author_name, author_kind, agent, seq, created, changes, record_id. `event` for `kind: "derived"` has `type` = the Swift case name plus that case's fields: `startedWaitingForMe`/`startedWaitingOnDirector` {key, title}; `botClaimEnded` {bot, key, title, mine}; `stuck` {key, title, state (the raw value, e.g. "in-review"), hours}; `connectionChanged` {from, to} as the strings connecting / live / reconnecting / offline / needsLogin.

**Reply lines** (what a hook may print on stdout; everything else is ignored so hooks can log freely): each non-empty line that is a JSON object with at least one of `notify`, `sound`, `bounce` equal to `true` becomes one `RuleAction(title: title ?? board, body: body ?? "", notify:, sound:, bounce:)`. Missing flags are false. Non-JSON lines, objects without a true flag (`{"log":"…"}`, `{"notify":false}`) and blank lines produce nothing. Reply lines are independent of the input: a hook may print zero, one or several.

**LLLClient, new file `HookRunner.swift`** (Process is allowed here):
```swift
public enum HookOutcome: Equatable, Sendable {
    case ok(actions: Int)
    case failed(exitCode: Int32, stderr: String)   // non-zero exit; stderr = its last 500 characters, trimmed
    case timedOut
    case couldNotStart(String)                     // Process.run() threw
}
public struct HookStatus: Equatable, Sendable, Identifiable {
    public var name: String        // file name in the hooks directory
    public var path: String
    public var runs: Int
    public var failures: Int       // failed + timedOut + couldNotStart
    public var lastRun: Date?
    public var lastOutcome: HookOutcome?
    public var id: String { path }
}
public struct HookRunResult: Equatable, Sendable {
    public var exitCode: Int32     // -1 when it could not start
    public var stdout: String      // the first 64 KiB only
    public var stderr: String      // the last 500 characters only
    public var timedOut: Bool
}
public enum HookProcess {
    /// Runs one executable with `input` on stdin and SIGKILLs it after `timeout` seconds.
    /// Never throws, never blocks the caller's thread (same shape as LLLRunner.run(_:input:)).
    public static func run(path: String, input: Data, environment: [String: String], timeout: TimeInterval) async -> HookRunResult
}
@MainActor @Observable
public final class HookRunner {
    public let directory: URL
    public private(set) var hooks: [HookStatus]           // sorted by name; [] = hooks are off
    public var isActive: Bool { !hooks.isEmpty }
    /// The app sets this once; called on the main actor with the actions one hook run produced.
    public var onActions: (@MainActor ([RuleAction]) -> Void)?
    public init(directory: URL, environment: [String: String], timeout: TimeInterval = 10, maxConcurrent: Int = 4)
    /// Lists the executables in `directory`: regular files (check the type: `isExecutableFile` is also true for
    /// directories), name not starting with ".", user-executable bit set (FileManager.isExecutableFile(atPath:)).
    /// A missing directory gives [] and is NOT created. Statuses of
    /// hooks still present are kept; vanished hooks are dropped.
    public func rescan()
    /// Queues one job per (hook, envelope) and returns at once. Nothing happens when `hooks` is empty.
    public func dispatch(_ envelopes: [HookEnvelope])
    /// Returns when every queued job has finished (for tests and quit).
    public func drain() async
}
```
Running: jobs sit in a FIFO array; one drain Task takes batches of at most `maxConcurrent` jobs holding at most one job per hook (so a hook sees its events in order), runs the batch with `withTaskGroup`, then updates `hooks[i]` (runs, failures, lastRun = `Date()`, lastOutcome) and calls `onActions(parseHookOutput(result.stdout, board: envelope.name))` when the run was ok and produced actions. Queue cap 1000 jobs: beyond it the oldest are dropped (hooks are best-effort). Stdin gets `envelope.encodedLine() + "\n"` then end of input. The hook's environment is `environment` plus `VISUA_LLL_BOARD` (board id), `VISUA_LLL_TEAM`, `VISUA_LLL_KIND`; its working directory is `directory`. **SIGPIPE:** a hook that exits without reading stdin makes our write fail with EPIPE, which by default kills the whole app; `HookProcess` must call `signal(SIGPIPE, SIG_IGN)` once (a `static let` that runs before the first process) and ignore the write error. Timeout: after `process.run()`, `DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { if process.isRunning { kill(process.processIdentifier, SIGKILL) } }`; a killed hook is `.timedOut`. Read stdout and stderr to the end on background queues as `LLLRunner` does (waiting first deadlocks), then cut to the caps.

**AppConfigStore:** `public var hooksDirectory: URL { directory.appendingPathComponent("hooks") }` (so `VISUA_LLL_CONFIG_HOME` and `XDG_CONFIG_HOME` keep working; the default is `~/.config/visua-lll/hooks`).

**Workbench:** `public let hooks: HookRunner`, created in init with `store.hooksDirectory` and `environment`. `refresh()` calls `hooks.rescan()` first. `evaluateRules(now:)` additionally, for every entry that has a `before` and only when `hooks.isActive`, calls `hooks.dispatch(hookEnvelopes(board: entry.id, team: entry.ref.teamKey, name: entry.name, before: before, after: current, derived: events))` with the same `events` it already computed (hooks get every derived event; the rule switches only filter the built-in actions). The first evaluation per board still only records state, so nothing is replayed at launch. `stopAll()` is unchanged (queued hook jobs may be abandoned at quit).

**App (views only; no Process in the app target):** in `RootView.onAppear` set `workbench.hooks.onActions = { RuleActions.perform($0) }`. Settings gains a "Hooks" card under the rules: the directory path (`workbench.store.hooksDirectory.path`), the sentence "Off: put an executable in this folder to turn hooks on" when `hooks` is empty, else one row per hook (name, "N runs, M failed", last outcome as a short phrase: "ok", "exit 3: oops", "timed out", "could not start"), a "Rescan" button, and `.onAppear { workbench.hooks.rescan() }`. DESIGN.md style like the rule cards.

## Rules (examples below are one @Test each; you write them)
- Envelope keys are sorted and the line has no newline; `v` is always 1.
- `newWatchEvents` compares cursors only; events that left `after.activity` (cap 500) are simply not reported.
- A hook's reply is parsed only when it exited 0 and in time; a failing hook's stdout is ignored.
- Statuses are per file name; rescanning never resets a surviving hook's counters.
- Tests never touch `~/.config/visua-lll`: every test writes its scripts into a fresh temp directory and the Workbench rows pass `store: AppConfigStore(directory:)`.

| # | Input | Expected |
|---|---|---|
| 1 | before.activity = [e2, e1] (seq 2, 1, cursors "c2", "c1"); after.activity = [e4, e3, e2, e1] | `newWatchEvents` == [e3, e4] |
| 2 | after.activity == before.activity, and separately after.activity empty with before non-empty | `[]` both times |
| 3 | `HookEnvelope(board: "http://a:1#VIS", team: "VIS", name: "VIS", payload: .derived(.startedWaitingForMe(key: "T-1", title: "one")))` | `encodedLine()` == `{"board":"http://a:1#VIS","event":{"key":"T-1","title":"one","type":"startedWaitingForMe"},"kind":"derived","name":"VIS","team":"VIS","v":1}` |
| 4 | `.watch` envelope of an event with cursor "c3", topic "issues", action "update", key "T-1", authorName "Dan", seq 3, created 2026-01-02T12:00:00Z, changes ["state": Change(from: .string("todo"), to: .string("in-progress"))], recordID nil | decoding the line with `LLLJSON.decode(JSONValue.self, …)`: kind "watch"; event.cursor "c3"; event.author_name "Dan"; event.seq 3; event.created "2026-01-02T12:00:00.000Z"; event.changes.state.to "in-progress"; event.record_id is null |
| 5 | three `.derived` envelopes: botClaimEnded(bot "bot-a", key "T-3", title "t", mine true); stuck(key "T-6", title "t", state .inReview, hours 25); connectionChanged(from .live, to .offline(nil)) | decoded `event`s: {type "botClaimEnded", bot "bot-a", mine true}; {type "stuck", state "in-review", hours 25}; {type "connectionChanged", from "live", to "offline"} |
| 6 | `hookEnvelopes` with the states of row 1 and derived = [.startedWaitingForMe(key: "T-1", title: "one")] | 3 envelopes: `.watch(e3)`, `.watch(e4)`, then the derived one; every `board` == "http://a:1#VIS", `kind`s == ["watch", "watch", "derived"] |
| 7 | `parseHookOutput("{\"notify\":true,\"body\":\"hi\"}\n", board: "VIS")` | `[RuleAction(title: "VIS", body: "hi", notify: true, sound: false, bounce: false)]` |
| 8 | one line `{"title":"Deploy","body":"done","sound":true,"bounce":true}` | title "Deploy", body "done", notify false, sound true, bounce true |
| 9 | lines: `starting`, `{"log":"x"}`, `{"notify":false}`, `` (blank), `[1,2]` | `[]` |
| 10 | `{"notify":true,"body":"a"}`, blank line, `  {"sound":true,"body":"b"}  ` (leading/trailing spaces) | two actions, bodies ["a", "b"] in order |
| 11 | `HookRunner(directory: <temp>/none, …)`; `rescan()` | `hooks == []`, `isActive == false`, and `<temp>/none` still does not exist (write in Tests/LLLClientTests) |
| 12 | temp dir with `a.sh` (0755), `b.txt` (0644), `.hidden` (0755), subdirectory `d` (0755) | `hooks.map(\.name) == ["a.sh"]` |
| 13 | `a.sh` = `#!/bin/sh` / `cat > "$0.in"` / `echo "$VISUA_LLL_BOARD" > "$0.env"` / `echo '{"notify":true,"body":"got it"}'`; `onActions` appends to an array; `dispatch([row-3 envelope])`; `await drain()` | `a.sh.in` == envelope.encodedLine() + "\n"; `a.sh.env` == "http://a:1#VIS\n"; received == [RuleAction(title: "VIS", body: "got it", notify: true, sound: false, bounce: false)]; status runs 1, failures 0, lastOutcome `.ok(actions: 1)`, lastRun != nil |
| 14 | `a.sh` = `#!/bin/sh` / `echo oops >&2` / `exit 3` (never reads stdin); dispatch one envelope; drain | lastOutcome `.failed(exitCode: 3, stderr: "oops")`, failures 1, no actions received, and the test process is still alive (SIGPIPE ignored) |
| 15 | `a.sh` = `#!/bin/sh` / `sleep 30`; runner `timeout: 0.5`; dispatch one; drain | drain returns in under 5 s; lastOutcome `.timedOut`; failures 1 |
| 16 | `a.sh` = `#!/bin/sh` / `echo '{"notify":true}'` / `head -c 300000 /dev/zero \| tr '\0' x`; dispatch one; drain | lastOutcome `.ok(actions: 1)`; one action received; drain returns |
| 17 | one hook `a.sh` = `#!/bin/sh` / `cat >> "$0.in"` (append); dispatch three envelopes with derived keys "T-1", "T-2", "T-3"; drain | `a.sh.in` has 3 lines, in that order; runs 3 |
| 18 | six hooks `h1.sh`…`h6.sh`, each `sleep 0.3`; `maxConcurrent: 2`; dispatch one envelope; time `drain()` | elapsed ≥ 0.8 s (three batches); every hook has runs 1, failures 0 |
| 19 | `Workbench(environment: [:], home: NSTemporaryDirectory(), builderOverride: Fake.builder(), urlsOverride: ["http://a:1"], store: AppConfigStore(directory: tmp))` with `tmp/hooks/a.sh` (0755, `exit 0`); `await refresh()` | `w.hooks.hooks.map(\.name) == ["a.sh"]`; a second Workbench whose store directory has no `hooks` folder has `hooks.isActive == false` after refresh; `evaluateRules(now:)` twice returns `[]` both times (as row 8 of task 026) |

Rows 1–10 go in `Tests/LLLCoreTests/HooksTests.swift`, rows 11–19 in `Tests/LLLClientTests/HookRunnerTests.swift` (`@MainActor`, `.serialized`, time limit as the other client suites; `chmod` via `FileManager.setAttributes([.posixPermissions: 0o755], …)`; drain, then `stopAll()` where a Workbench is involved).

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
test -f Tests/LLLCoreTests/HooksTests.swift || { echo "missing HooksTests.swift"; exit 1; }
[ "$(grep -c '@Test' Tests/LLLCoreTests/HooksTests.swift)" -ge 10 ] || { echo "expected one test per example row (1-10)"; exit 1; }
test -f Tests/LLLClientTests/HookRunnerTests.swift || { echo "missing HookRunnerTests.swift"; exit 1; }
[ "$(grep -c '@Test' Tests/LLLClientTests/HookRunnerTests.swift)" -ge 9 ] || { echo "expected one test per example row (11-19)"; exit 1; }
grep -q 'public func parseHookOutput(_ stdout: String, board: String) -> \[RuleAction\]' Sources/LLLCore/Hooks.swift || { echo "parseHookOutput signature changed"; exit 1; }
grep -q 'public func newWatchEvents(before: BoardState, after: BoardState) -> \[WatchEvent\]' Sources/LLLCore/Hooks.swift || { echo "newWatchEvents signature changed"; exit 1; }
grep -q 'signal(SIGPIPE, SIG_IGN)' Sources/LLLClient/HookRunner.swift || { echo "SIGPIPE must be ignored before writing to a hook"; exit 1; }
grep -q 'hooksDirectory' Sources/LLLClient/AppConfigStore.swift || { echo "AppConfigStore.hooksDirectory missing"; exit 1; }
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift Tests/LLLCoreTests/DerivedEventsTests.swift Tests/LLLCoreTests/RulesTests.swift Tests/LLLClientTests/RulesTests.swift Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-027-base HEAD -- $protected; then echo "protected files changed"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit)|Process\(|FileManager|Date\(\)|signal\(' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|HookProcess|FileManager|JSONDecoder|LLLJSON|Timer\b|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders and performs actions only"; exit 1; fi
grep -rq 'hooksDirectory' Sources/VisuaLLL || { echo "Settings must show the hooks directory"; exit 1; }
grep -rq 'onActions' Sources/VisuaLLL || { echo "the app must wire hook actions to RuleActions.perform"; exit 1; }
if grep -rnE 'config/visua-lll|\.config' Tests/LLLClientTests/HookRunnerTests.swift; then echo "tests must use temp directories, never the real config home"; exit 1; fi
echo GATE-027-PASSED
```
For Dan, after accepting: `mkdir -p ~/.config/visua-lll/hooks` and a first hook
```sh
#!/bin/sh
# ~/.config/visua-lll/hooks/comments.sh (chmod +x): a sound for every new comment, with the key in a notification
jq -c 'select(.kind=="watch" and .event.topic=="comments" and .event.action=="create")
       | {notify:true, sound:true, title:.name, body:("New comment on " + .event.key)}'
```
then ⌘, shows it under Hooks with its run count.

## Worker prompt
```text
You are implementing task 027 of visua-lll: hooks, executables in the config directory fed board events as JSON. Follow tasks/PROTOCOL.md (your issue VIS-24 is already claimed and started for you).

Read tasks/027-hooks.md (design, envelope, reply lines, rules, the example table, Acceptance), then Sources/LLLCore/DerivedEvents.swift, Rules.swift, WatchEvent.swift, JSONValue.swift, Change.swift, BoardReducer.swift (how activity is kept), Sources/LLLClient/LLLRunner.swift (how a child is run and read without deadlock), AppConfigStore.swift, Workbench.swift (evaluateRules), Tests/LLLClientTests/AcceptanceProcessTests.swift (Fake.builder) and RulesTests.swift, and the app's RuleActions.swift, SettingsView.swift and VisuaLLLApp.swift. Write the tests for the example rows yourself, one @Test per row, named after it (rows 1-10 in Tests/LLLCoreTests/HooksTests.swift, rows 11-19 in Tests/LLLClientTests/HookRunnerTests.swift). Tests write their hook scripts into fresh temp directories, never into ~/.config.

Steps: 1) NOTES.md plan. 2) Hooks.swift (envelope, newWatchEvents, hookEnvelopes, parseHookOutput; Encodable for JSONValue and Change) + rows 1-10; swift test; commit. 3) HookRunner.swift (HookProcess.run with SIGPIPE ignored and the SIGKILL timeout, then HookRunner) + AppConfigStore.hooksDirectory + rows 11-18; swift test; commit. 4) Workbench: hooks, rescan in refresh, dispatch in evaluateRules + row 19; swift test; commit. 5) App: onActions wiring, Hooks card in Settings; swift build; commit. 6) scripts/gate.sh 027 -> GATE-027-PASSED; finish per PROTOCOL.md, listing what you could not verify (the Settings card, a real hook from the running app).
If a row contradicts the rules, ask @director with the row and what you computed; do not adjust the row.
```

## Review notes (director)
- (none yet)

- 2026-12-05 (orchestrator): accepted after one board-driven correction.
