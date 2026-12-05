# 004: BoardState, reduce, plan

Status: accepted · lll issue VIS-7 · review notes at the bottom

## Goal
The pure heart of the app in `LLLCore`: the board state, the reducer that applies events to it, and the planner that turns a watch event into effects. A session recorded from real lll must fold to the recorded end snapshot.

## Context the worker needs
- `Tests/LLLCoreTests/AcceptanceReducerTests.swift` (director-owned; defines the API by use).
- `docs/ARCHITECTURE.md` sections "Data flow per board" and "State and reducer"; `docs/DECISIONS.md` D4.
- Existing models in `Sources/LLLCore` (task 003).

## Priorities (in order)
1. The acceptance test passes unchanged, including `recordedSessionFoldsToT1`.
2. `reduce` and `plan` are pure functions: no IO, no globals, no dates read from the clock.
3. Small. This is roughly 100 lines of implementation.

## Latitude
File names, whether `reduce`/`plan` are free functions calling helpers, extra tests of your own in a new file.

## APIs to use
Plain Swift value types (`struct`, `enum`, `Dictionary`, `Array`). Nothing from Foundation beyond what the models already use.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "$out" | tail -40; exit 1; }
echo "$out" | tail -3
echo "$out" | grep -Eq 'Suite "?AcceptanceReducer"? passed'
echo "$out" | grep -Eq 'Suite "?AcceptanceDecoding"? passed'
protected="Package.swift fixtures Tests/LLLCoreTests/AcceptanceDecodingTests.swift Tests/LLLCoreTests/AcceptanceReducerTests.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md"
if ! git diff --quiet task-004-base HEAD -- $protected; then echo "protected files changed since task-004-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|Process\(|URLSession|FileManager|Date\(\)' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
echo GATE-004-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 004 of visua-lll: the board state, reducer and planner in the pure library target LLLCore. Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-7.

Then read: tasks/004-state-reducer-plan.md, Tests/LLLCoreTests/AcceptanceReducerTests.swift (the specification: it shows every type, case and function you must provide and the exact behaviour expected), and docs/ARCHITECTURE.md sections "Data flow per board" and "State and reducer". You may not edit the acceptance tests, TestSupport.swift or fixtures/.

Shell note: when you pass text to `lll issue comment`, put it in single quotes and do not use backticks inside it (zsh runs backticks as commands; that garbled a comment in the last task).

What matters most, in order:
1. `swift test` passes with the acceptance tests unchanged, including recordedSessionFoldsToT1.
2. reduce and plan are pure: no IO, no clock, no globals.
3. Keep it small: about 100 lines of implementation is expected. Do not pad or trim to that number.

Create in Sources/LLLCore (all `public`, `Equatable`, `Sendable`):

- `enum Connection { case connecting, live, reconnecting, offline(Diagnostic?), needsLogin }`
- `struct BoardState` with `var issues: [String: Issue]` (keyed by issue record id), `var members: [String: Member]` (keyed by member id), `var me: Identity?`, `var activity: [WatchEvent]` (newest first), `var connection: Connection`, `var lastCursor: String?`; `public init()` giving the empty state with `connection == .connecting`; `public static let activityLimit = 500`.
- `enum BoardEvent` (Sendable; Equatable not required): 
    `.snapshot(issues: [Issue], members: [Member], me: Identity?)`
    `.issueFetched(Issue)`
    `.issueGone(key: String)`
    `.issueRemoved(id: String)`
    `.activity(WatchEvent)`
    `.connection(Connection)`
- `public func reduce(_ state: BoardState, _ event: BoardEvent) -> BoardState`
    snapshot      replaces issues, members and me entirely; leaves activity, lastCursor and connection alone
    issueFetched  inserts or replaces by issue.id
    issueGone     removes the issue whose `key` matches (no change if none)
    issueRemoved  removes by id (no change if absent)
    activity      if an event with the same `cursor` is already in `activity`, the state is returned unchanged (delivery is at-least-once); otherwise the event is put at the FRONT, the array is cut to `activityLimit`, and `lastCursor` becomes the event's cursor
    connection    sets `connection`
- `enum Effect { case refetch(key: String), remove(issueID: String) }`
- `public func plan(_ event: WatchEvent) -> [Effect]`
    topic "issues" and action "delete" and a non-nil recordID  ->  [.remove(issueID: recordID)]
    otherwise, a non-empty key                                 ->  [.refetch(key: key)]
    otherwise                                                  ->  []
  The planner never looks inside the event's record beyond recordID (decision D4: events are notices, the CLI is re-asked for the data).

Your call (decide and move on): file names, helper functions, extra tests of your own in a NEW test file.

If recordedSessionFoldsToT1 fails after the unit-style tests pass, the message names the issue key that differs. Print both versions and compare field by field before changing anything, for example in a scratch test: `dump(s.issues[id])` and `dump(want)`. Do not "fix" it by loosening equality or by editing the test or fixtures. If the two real objects truly differ in a field, that is a finding about lll: stop and ask the director with the field name and both values.

Not in this task: attention rules, sidebar summaries, columns, invocation building, anything in LLLClient or the app. Put ideas under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-7.
2. Connection, BoardState, BoardEvent, Effect, with reduce and plan as stubs that compile. `swift build`. Commit.
3. Implement reduce and plan. `swift test`. Fix failures one at a time. Commit when green.
4. `scripts/gate.sh 004` must end with GATE-004-PASSED. Then finish as PROTOCOL.md says.
```

## Review notes (director)
- 2026-12-05: accepted at 2921998. Gate passed on the first run, about one minute of worker time, no questions. reduce and plan are 50 lines, pure. The recorded real session folds to snapshot-t1 with full `Issue` equality.
- A precise spec plus a compiling director-owned test made this a one-shot. Next briefs also ship director-written signature stubs so the test compiles before hand-off.
