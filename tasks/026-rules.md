# 026: built-in rules with switches (notification, sound, Dock bounce)

Status: accepted · lll issue VIS-23 · review notes at the bottom

## Goal
A person can switch on a handful of rules ("tell me when something starts waiting for me", "when one of my bots finishes or loses a claim", "when an issue is stuck", "when a board goes offline or comes back") and choose how each one gets their attention. Built on `derivedEvents` (task 025, `Sources/LLLCore/DerivedEvents.swift`). Read-only toward lll, as always.

## Design (follow it; details are your call)
**LLLCore (pure), new file `Rules.swift`:**
```swift
public enum RuleKind: String, Codable, CaseIterable, Sendable { case waitingForMe, waitingOnDirector, botClaimEnded, stuck, connection }
public struct RuleSetting: Codable, Equatable, Sendable { public var notify: Bool; public var sound: Bool; public var bounce: Bool }
public struct RuleSettings: Codable, Equatable, Sendable {
    public var rules: [RuleKind: RuleSetting]   // missing kind = all off
    public var stuckAfterHours: Int             // default 24
    public static let defaults: RuleSettings    // waitingForMe: notify; botClaimEnded (mine only): notify; others off; 24 h
}
public struct RuleAction: Equatable, Sendable { public var title: String; public var body: String; public var notify: Bool; public var sound: Bool; public var bounce: Bool }
public func ruleActions(for events: [DerivedEvent], board: String, settings: RuleSettings) -> [RuleAction]
```
`AppConfig` gains `public var rules: RuleSettings` (decoding an old config.json without it gives `.defaults`).

**LLLClient:** `Workbench` keeps the last `BoardState` per entry it has evaluated; a `public func evaluateRules(now: Date) -> [RuleAction]` compares each entry's last seen state with its current one through `derivedEvents` and `ruleActions`, then remembers the current state. The first evaluation of a board only records its state (no flood of events at launch). `public func setRules(_:)` saves them like other config. A `public func ruleTicks() -> AsyncStream<Void>` yields once a minute while the stuck rule is on (Task.sleep loop; no Timer).

**App (views only, plus AppKit for the actions):** call `evaluateRules(now: Date())` whenever any board's state changes (`.onChange` on a cheap summary such as each entry's lastCursor and connection) and on each `ruleTicks()` tick; perform each action: `UNUserNotificationCenter` (request authorization once, on the first rule switched on that uses notify; when it is unavailable, as under `swift run` without a bundle, skip silently), `NSSound(named: "Glass")?.play()`, `NSApp.requestUserAttention(.informationalRequest)`. A Settings window (`Settings { }` scene, ⌘,) lists the five rules with three toggles each and the stuck-hours stepper, in DESIGN.md style.

## Rules for `ruleActions` (examples below are one @Test each; you write them)
- An event maps to its kind; if the kind's setting has all three off, no action.
- `botClaimEnded` with `mine == false` produces no action (only your own bots).
- title = board name; body by kind: waitingForMe "KEY is waiting for you: TITLE"; waitingOnDirector "KEY needs its director: TITLE"; botClaimEnded "BOT finished or released KEY: TITLE"; stuck "KEY has been STATE for N h: TITLE" (STATE as the raw value, e.g. in-review); connection "Board is offline" / "Board is live again" (offline means `to` is not live).
- One action per event, in event order.

| # | Input | Expected |
|---|---|---|
| 1 | defaults; one waitingForMe event T-1 "one" on board "VIS" | one action: title "VIS", body "T-1 is waiting for you: one", notify true, sound false, bounce false |
| 2 | defaults; waitingOnDirector event | no actions (off by default) |
| 3 | defaults; botClaimEnded mine false | no actions |
| 4 | defaults; botClaimEnded bot-a T-3 "three" mine true | body "bot-a finished or released T-3: three", notify true |
| 5 | stuck on with sound only; stuck T-6 in-review 25 h "six" | body "T-6 has been in-review for 25 h: six", notify false, sound true, bounce false |
| 6 | connection on (notify); live → offline(nil), then offline → live | bodies "Board is offline", "Board is live again" |
| 7 | AppConfig JSON without "rules" | decodes with `rules == .defaults` |
| 8 | Workbench (fake lll): first evaluateRules after refresh returns []; a second call with no change returns [] | (write in Tests/LLLClientTests) |

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
test -f Tests/LLLCoreTests/RulesTests.swift || { echo "missing RulesTests.swift"; exit 1; }
[ "$(grep -c '@Test' Tests/LLLCoreTests/RulesTests.swift)" -ge 7 ] || { echo "expected one test per example row"; exit 1; }
grep -rq 'evaluateRules' Tests/LLLClientTests || { echo "row 8 test missing"; exit 1; }
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-026-base HEAD -- $protected; then echo "protected files changed"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit)|Process\(|FileManager|Date\(\)' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|JSONDecoder|LLLJSON|Timer\b|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders and performs actions only"; exit 1; fi
grep -rq 'requestUserAttention' Sources/VisuaLLL || { echo "Dock bounce action missing"; exit 1; }
echo GATE-026-PASSED
```
For Dan: ⌘, opens Settings; switch on "stuck" with sound; with the bundled app, notifications ask for permission the first time.

## Worker prompt
```text
You are implementing task 026 of visua-lll: built-in rules with switches. Follow tasks/PROTOCOL.md (your issue VIS-23 is already claimed and started for you).

Read tasks/026-rules.md (design, rules, example table, Acceptance), then Sources/LLLCore/DerivedEvents.swift, AppConfig.swift, Sources/LLLClient/Workbench.swift and AppConfigStore.swift, and the app's VisuaLLLApp.swift. Write the tests for the example rows yourself (rows 1-7 in Tests/LLLCoreTests/RulesTests.swift, row 8 in a new file under Tests/LLLClientTests), one @Test per row, named after it.

Steps: 1) NOTES.md plan. 2) Rules.swift + AppConfig field + RulesTests; swift test; commit. 3) Workbench evaluateRules/setRules/ruleTicks + row 8; swift test; commit. 4) App: evaluation triggers, the three actions, Settings window; swift build; commit. 5) scripts/gate.sh 026 -> GATE-026-PASSED; finish per PROTOCOL.md, listing what you could not verify (notifications, sound, bounce, the Settings window).
If a row contradicts the rules, ask @director with the row and what you computed.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted at 5abed86, first run, about seven minutes, board-driven. Not verifiable by the worker: notifications, sound, bounce, Settings window.
