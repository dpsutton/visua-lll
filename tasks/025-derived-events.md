# 025: derived events in the core (M5 foundation)

Status: accepted · lll issue VIS-22 · first task taken from the board by `scripts/worker.sh` (D16)

## Goal
A pure function in LLLCore that compares the board before and after a change and says what happened in terms a person cares about. M5's rules (VIS-23) and hooks (VIS-24) are built on it.

## Signatures (put them in `Sources/LLLCore/DerivedEvents.swift`)
```swift
public enum DerivedEvent: Equatable, Sendable {
    case startedWaitingForMe(key: String, title: String)          // entered waitingForMe(state)
    case startedWaitingOnDirector(key: String, title: String)     // entered waitingOnDirector(state)
    case botClaimEnded(bot: String, key: String, title: String, mine: Bool) // a bot's claim on an issue went away
    case stuck(key: String, title: String, state: IssueState, hours: Int)  // see rule 4
    case connectionChanged(from: Connection, to: Connection)       // only between "live" and anything else
}
public func derivedEvents(before: BoardState, after: BoardState, now: Date, stuckAfterHours: Int) -> [DerivedEvent]
```

## Rules
1. `startedWaitingForMe`: issue id in `waitingForMe(after)` and not in `waitingForMe(before)`. Same idea for `startedWaitingOnDirector` with `waitingOnDirector`.
2. `botClaimEnded`: for every issue whose `before` claim's member is a bot (`members[...].kind == "bot"`) and whose `after` claim is nil or held by a different member (an issue deleted in `after` counts too, using `before`'s key and title). `bot` is the member's name; `mine` as in `activeBots`.
3. `connectionChanged`: when `before.connection == .live` and `after.connection != .live`, or the reverse. Nothing for changes between two non-live states.
4. `stuck`: an open issue in `after` whose `lastActivity` is older than `stuckAfterHours` relative to `now`, and was NOT already older than that in `before` judged at the same `now` (so each issue is reported once when it crosses the line, and again only if it had activity and went quiet again). `hours` = whole hours since `lastActivity`. Issues with nil `lastActivity` are never stuck. `stuckAfterHours <= 0` turns the rule off.
5. Order of the result: by rule number (1 waiting-for-me, 1 waiting-on-director, 2, 4, 3 last), then by issue number within a rule.
6. Pure: no clock (use `now`), no IO.

## Examples (each row is one @Test, named after it, in `Tests/LLLCoreTests/DerivedEventsTests.swift`; you write these tests)
| # | Before → after | Expected |
|---|---|---|
| 1 | me = p1; T-1 created by p1 goes from in-progress to in-review | `[.startedWaitingForMe(key: "T-1", …)]` |
| 2 | T-1 already in-review before and after (title changed) | `[]` |
| 3 | T-2 gains label needs-director | `[.startedWaitingOnDirector(key: "T-2", …)]` |
| 4 | bot b1 (owner p1, me p1) holds T-3's claim before; after: claim nil | `[.botClaimEnded(bot: "bot-a", key: "T-3", …, mine: true)]` |
| 5 | person p2 holds T-4's claim before; after nil | `[]` (not a bot) |
| 6 | T-5 claimed by b1 before; T-5 deleted after | `[.botClaimEnded(…, key: "T-5", …)]` |
| 7 | now = 2026-01-02T12:00Z, stuckAfterHours 24; T-6 lastActivity 2026-01-01T11:00Z in after, 2026-01-01T13:00Z in before | `[.stuck(key: "T-6", state: …, hours: 25)]` |
| 8 | as 7 but before's lastActivity is also 11:00Z | `[]` (already reported) |
| 9 | as 7 but stuckAfterHours 0 | `[]` |
| 10 | connection .live → .offline(nil) | `[.connectionChanged(from: .live, to: .offline(nil))]`; `.offline(nil) → .reconnecting` gives `[]` |
| 11 | rows 1, 4 and 10 happening in one step | the three events in rule order: waiting-for-me, bot claim ended, connection |

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
test -f Tests/LLLCoreTests/DerivedEventsTests.swift || { echo "missing DerivedEventsTests.swift"; exit 1; }
[ "$(grep -c '@Test' Tests/LLLCoreTests/DerivedEventsTests.swift)" -ge 11 ] || { echo "expected one test per example row (11)"; exit 1; }
grep -q 'public func derivedEvents(before: BoardState, after: BoardState, now: Date, stuckAfterHours: Int) -> \[DerivedEvent\]' Sources/LLLCore/DerivedEvents.swift || { echo "signature changed"; exit 1; }
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests Tests/LLLCoreTests/TestSupport.swift Sources/LLLClient Sources/VisuaLLL Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-025-base HEAD -- $protected; then echo "this task adds DerivedEvents.swift and its test only"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit)|Process\(|FileManager|Date\(\)' Sources/LLLCore; then echo "LLLCore must stay pure (use now:)"; exit 1; fi
echo GATE-025-PASSED
```

## Worker prompt
```text
You are implementing task 025 of visua-lll: derived events, a pure function in LLLCore. Follow tasks/PROTOCOL.md (your issue VIS-22 is already claimed and started for you; do not change its state).

Read tasks/025-derived-events.md (signatures, rules, the example table, the Acceptance block), then Sources/LLLCore/Derived.swift, Waiting.swift and BoardState.swift for what you will call, and Tests/LLLCoreTests/AcceptanceDerivedTests.swift for how test boards are built. Write Sources/LLLCore/DerivedEvents.swift with exactly the given signatures, and Tests/LLLCoreTests/DerivedEventsTests.swift with one @Test per example row, named after it (row1_…, row2_…). Change nothing else.

Steps: 1) NOTES.md plan. 2) The test file with all 11 rows; commit. 3) The implementation; swift test; commit when green. 4) scripts/gate.sh 025 must end with GATE-025-PASSED. Then finish per PROTOCOL.md.
If a row contradicts the rules, ask @director with the row and what you computed; do not adjust the row.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted at cfe08dc. First task driven by the board (D16): lll issue next offered VIS-22, worker.sh claimed it, the agent wrote 11 row tests and the code, worker.sh reported the gate and moved it to in-review, which woke the orchestrator. Closed without a forced release.
