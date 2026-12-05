# 005: derived views, invocation builder, config-file parsing

Status: accepted · lll issue VIS-8 · review notes at the bottom

## Goal
The rest of the pure core: what the sidebar, board and attention views show (derived from `BoardState`), how every `lll` process is invoked, and which servers this machine knows about.

## Context the worker needs
- `Sources/LLLCore/Derived.swift` and `Sources/LLLCore/Invocation.swift`: director-provided types and signatures with `fatalError("task 005")` bodies. Fill in the bodies only.
- `Tests/LLLCoreTests/AcceptanceDerivedTests.swift` (director-owned; exact expected values).
- `docs/DECISIONS.md` D2, D3, D5, D6.

## Priorities (in order)
1. The acceptance tests pass unchanged.
2. Pure functions only; signatures unchanged.
3. Plain, readable code. No cleverness, no caching.

## Latitude
Private helpers, their names, extra tests in a new file.

## APIs to use
`Dictionary`, `Array.sorted(by:)`, `Set`; `String.split`, `trimmingCharacters(in:)`, `hasPrefix`. No regular expressions needed; no TOML library.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "$out" | tail -40; exit 1; }
echo "$out" | tail -3
for s in AcceptanceDerived AcceptanceInvocation AcceptanceReducer AcceptanceDecoding; do echo "$out" | grep -Eq "Suite \"?$s\"? passed" || { echo "suite $s did not pass"; exit 1; }; done
protected="Package.swift fixtures Tests/LLLCoreTests/AcceptanceDecodingTests.swift Tests/LLLCoreTests/AcceptanceReducerTests.swift Tests/LLLCoreTests/AcceptanceDerivedTests.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md"
if ! git diff --quiet task-005-base HEAD -- $protected; then echo "protected files changed since task-005-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources/LLLCore; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|Process\(|URLSession|FileManager|Date\(\)|ProcessInfo' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
if ! git diff task-005-base HEAD -- Sources/LLLCore/Derived.swift Sources/LLLCore/Invocation.swift | grep -E '^-\s*public ' | grep -vq 'fatalError'; then :; else echo "a public declaration was removed or changed"; exit 1; fi
echo GATE-005-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 005 of visua-lll: fill in the bodies of the pure functions in Sources/LLLCore/Derived.swift and Sources/LLLCore/Invocation.swift. Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-8.

Then read: tasks/005-derived-invocation-config.md, the two source files (every function currently says fatalError("task 005")), and Tests/LLLCoreTests/AcceptanceDerivedTests.swift, which has the exact expected results. You may not edit acceptance tests, TestSupport.swift, fixtures/, or the names, parameters and return types in the two source files. Replace each fatalError body; add private helpers as you like.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

What matters most, in order:
1. `swift test` passes with all acceptance tests unchanged.
2. Pure functions; signatures unchanged; no IO, no clock, no ProcessInfo.
3. Plain readable code. No caching, no cleverness.

Definitions. "me" is `state.me` (may be nil). A member is a bot when `kind == "bot"`. Priority rank for sorting: 1, 2, 3, 4 come first in that order, then 0 (none) last.

Derived.swift
- columns: always exactly five columns, in this order: backlog, todo, inProgress, inReview, done. Cancelled issues are left out. An issue whose state is `.unknown(...)` goes in the backlog column. Inside a column sort by priority rank, then by `number` ascending.
- myBotIDs: ids of members that are bots with `owner == me.id`. Empty when me is nil.
- waitingForMe: empty when me is nil. Otherwise the issues with `state == .inReview` where at least one of `creator`, `assignee`, `claim?.member` is my id or one of myBotIDs. Sort by `lastActivity` newest first (nil last), ties by `number` ascending.
- activeBots: one entry per issue that has a claim whose `claim.member` is a bot in `state.members`. name = that member's name, agent = claim.agent, issueKey/issueTitle from the issue, mine = (member.owner == me?.id, false when me is nil). Sort by name, then by issue `number`.
- attention: waiting = waitingForMe(state); bots = activeBots(state); mine = open issues (`state.isOpen`) where `assignee == me.id` or `claim?.member == me.id`, excluding any issue already in `waiting`, sorted by priority rank then number. `mine` is empty when me is nil.
- sidebarSummary: inProgress and inReview are counts of issues in those states; waitingForMe is the count of waitingForMe(state); activeBots is the distinct bot names from activeBots(state), sorted; lastActivity is the latest `lastActivity` over all issues (nil when there is none).
- children(of:in:): issues whose `parent` equals the given id, sorted by number.
- isBlocked: true when any id in `issue.blockedBy` is either missing from `state.issues` or refers to an issue that `isOpen`. False when blockedBy is empty or all blockers are done or cancelled.

Invocation.swift
- make(apiURL:team:_:): executable and workingDirectory (= home) from the builder. arguments = ["--json-errors"] + the given arguments + (["--team", team] when team is not nil). environment = baseEnvironment with these keys removed: LLL_TOKEN, LLL_TEAM, LLL_WEB_URL, LLL_SORT, LLL_AGENT, LLL_URL; then LLL_URL set to apiURL and LLL_AUTO_UPDATE set to "0".
- The named commands all go through make:
    teamList    ["team","list","--json"]                                   no team
    whoami      ["whoami","--json"]                                        no team (lll rejects --team here; verified)
    memberList  ["member","list","--json"]                                 no team
    issueList   ["issue","list","--json","--limit","500","--page","<page>"]  team = board.teamKey, apiURL = board.apiURL
    issueView   ["issue","view",key,"--json"]                              team
    watch       ["watch","--json","--activity"] then ["--after",cursor] only when cursor is not nil   team
    search      ["search",text,"--json"]                                   team
    docRaw      ["doc","view",slug,"--raw"]                                team
- LLLConfigFiles.directory: the first non-empty of environment["LLL_CONFIG_HOME"], environment["XDG_CONFIG_HOME"], else home + "/.config"; then append "/lll".
- LLLConfigFiles.serverURLs: a tiny line-based reader, not a TOML parser. Process homeTOML first, then loginsTOML; nil means no file. For each line: trim whitespace; skip empty lines and lines starting with "#"; split at the FIRST "=" into key and value; trim both; strip one pair of surrounding quotes (either " or ') from each.
    in homeTOML: a line whose key is exactly `url` contributes its value (ignore web_url, token, everything else)
    in loginsTOML: a line whose key starts with http:// or https:// contributes its KEY (the value is a token: never return it)
  Remove one trailing "/" from each URL. Return them in the order found, without duplicates.

Your call (decide and move on): private helpers and their names; extra tests of your own in a NEW test file.

Not in this task: anything that runs a process or reads a file, anything in LLLClient or the app. Put ideas under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-8.
2. Invocation.swift bodies. `swift test --filter AcceptanceInvocation`. Commit when that suite is green.
3. Derived.swift bodies. `swift test --filter AcceptanceDerived`. Fix failures one at a time: each failure prints the expected and actual values. Commit when green.
4. `scripts/gate.sh 005` must end with GATE-005-PASSED. Then finish as PROTOCOL.md says.

If an expected value in the acceptance test seems to contradict the rules above, do not change the test: ask the director with the test line, the rule, and what your code returned.
```

## Review notes (director)
- 2026-12-05: accepted at 8e93300. Gate passed first run, no questions. Signature stubs + compiled acceptance test worked well: zero API drift.
- Found while writing the brief: `lll whoami --team X` is a usage error (exit 2), so the builder omits `--team` for whoami, team list and member list.
