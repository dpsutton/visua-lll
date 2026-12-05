# 008: Discovery and the visua-probe end-to-end check

Status: accepted · lll issue VIS-11 · review notes at the bottom

## Goal
The app can find the `lll` binary, the servers this machine is logged in to, and their boards. A small headless executable, `visua-probe`, runs the whole data path against the REAL lll CLI and prints what the sidebar would show, so the path is proven before any UI exists.

## Context the worker needs
- Stubs with `fatalError("task 008")`: `Sources/LLLClient/Discovery.swift`, `Sources/VisuaProbe/Probe.swift`.
- Director-owned test: `Tests/LLLClientTests/AcceptanceDiscoveryTests.swift`.
- Existing pieces to use: `LLLConfigFiles`, `LLLCommandBuilder`, `LLLRunner`, `BoardSession`, `sidebarSummary`.
- `docs/DECISIONS.md` D2, D3.
- A real lll server is running at http://127.0.0.1:8090 with teams VIS and FIX. The machine's own login (in ~/.config/lll) is the human member "dan".

## Priorities (in order)
1. The acceptance tests pass, and the gate's real-lll checks pass (they run `visua-probe` against the live server).
2. Discovery never throws and never blocks: a missing file or a dead server is a normal result.
3. The probe is a plain script-like program. It is a test tool, not a product.

## Latitude
Private helpers; the probe's internal structure; extra tests in new files.

## APIs to use
`FileManager.default.isExecutableFile(atPath:)`, `String(contentsOfFile:encoding:)` wrapped in `try?`, `withTaskGroup`, `ProcessInfo.processInfo.environment`, `NSHomeDirectory()`, `JSONSerialization.data(withJSONObject:options: [.sortedKeys])`, `setvbuf(stdout, nil, _IOLBF, 0)`, `Task.sleep(nanoseconds:)`, `exit(_:)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
  for s in AcceptanceDiscovery AcceptanceBoardClient AcceptanceBoardSession AcceptanceRunner AcceptanceWatchProcess AcceptanceWatchStatus AcceptanceDerived AcceptanceInvocation AcceptanceReducer AcceptanceDecoding; do echo "$out" | grep -Eq "Suite \"?$s\"? passed" || { echo "run $i: suite $s did not pass"; exit 1; }; done
done
echo "$out" | tail -1
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md"
if ! git diff --quiet task-008-base HEAD -- $protected; then echo "protected files changed since task-008-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources/LLLCore Sources/LLLClient Sources/VisuaProbe; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|URLSession' Sources/LLLCore Sources/LLLClient Sources/VisuaProbe; then echo "not allowed"; exit 1; fi
# --- real lll, as the machine's own login (no agent env) ---
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
probe=.build/debug/visua-probe
want=$(lll issue list --team VIS --json --limit 500 | jq .totalItems)
once=$("$probe" --timeout 20)
echo "$once" | jq -c 'select(.type=="board")|[.team,.connection,.issues,.me]'
echo "$once" | jq -es 'map(select(.type=="server" and .ok==true and (.teams|index("VIS"))))|length>=1' >/dev/null || { echo "no server line listing VIS"; exit 1; }
echo "$once" | jq -es --argjson want "$want" 'map(select(.type=="board" and .team=="VIS"))|length==1 and .[0].connection=="live" and .[0].issues==$want and .[0].me=="dan" and (.[0].url|startswith("http://127.0.0.1:"))' >/dev/null || { echo "VIS board line wrong (want $want issues, live, me dan)"; exit 1; }
echo "$once" | jq -es 'map(select(.type=="board" and .team=="FIX"))|length==1 and .[0].connection=="live"' >/dev/null || { echo "FIX board line wrong"; exit 1; }
mkdir -p .runs; "$probe" --watch 9 --timeout 20 > .runs/probe-watch.out & pp=$!
sleep 4
key=$( . ./agent-inkling.env; lll issue create "probe gate $(date +%s)" --team FIX --json | jq -r .key )
sleep 2
( . ./agent-inkling.env; lll issue delete "$key" --team FIX --yes >/dev/null 2>&1 )
wait $pp
jq -c 'select(.type=="board" and .team=="FIX")|.issues' .runs/probe-watch.out | tr '\n' ' '; echo
jq -es 'map(select(.type=="board" and .team=="FIX"))|map(.issues)|(length>=3) and (.[1]==.[0]+1) and (.[-1]==.[0])' .runs/probe-watch.out >/dev/null || { echo "probe --watch did not show the issue appear and disappear on FIX"; exit 1; }
sleep 1
if pgrep -f 'lll --json-errors watch' >/dev/null; then echo "leftover lll watch children"; exit 1; fi
echo GATE-008-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 008 of visua-lll: Discovery (find lll, servers and boards) and visua-probe (a headless end-to-end check against the real lll CLI). Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-11.

Then read: tasks/008-discovery-probe.md (including its Acceptance block, which runs your probe against the live server); the stubs Sources/LLLClient/Discovery.swift and Sources/VisuaProbe/Probe.swift; the director-owned test Tests/LLLClientTests/AcceptanceDiscoveryTests.swift; and skim Sources/LLLClient/BoardSession.swift, Sources/LLLCore/Invocation.swift and Sources/LLLCore/Derived.swift, which you will call. You may not edit acceptance tests, fixtures/, Package.swift (the director already added the visua-probe target), or the public names and signatures in Discovery.swift.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

What matters most, in order:
1. The acceptance tests pass and the gate's real-lll checks pass.
2. Discovery never throws and never blocks; a missing file or a dead server is a normal result.
3. The probe is a plain, short, script-like program: a test tool, not a product. No argument-parsing library, no abstractions.

Part A: Sources/LLLClient/Discovery.swift
- locateLLL(environment:): candidates in order: "/opt/homebrew/bin/lll", "/usr/local/bin/lll", then "<dir>/lll" for each non-empty directory in environment["PATH"] split on ":". Return the first for which `FileManager.default.isExecutableFile(atPath:)` is true, else nil.
- serverURLs(environment:home:): dir = LLLConfigFiles.directory(environment:home:). Read "<dir>/lll.toml" and "<dir>/logins.toml" with `try? String(contentsOfFile:encoding: .utf8)` (nil when missing). Return LLLConfigFiles.serverURLs(homeTOML:loginsTOML:). This is the only place the app reads lll's files (decision D3); it reads URLs only.
- boards(urls:builder:): `withTaskGroup(of: (Int, ServerBoards).self)`; one child task per URL running `LLLRunner.run(builder.teamList(apiURL: url))`. Exit code 0 and a decodable `ListEnvelope<Team>` gives ServerBoards(url, teams, failure: nil); otherwise teams [] and failure CommandFailure(exitCode:diagnostic:) (a decode error is exitCode 0, diagnostic nil). Collect by index so the result is in the same order as `urls`.

Part B: Sources/VisuaProbe/Probe.swift (replace the fatalError in `main`)
Command line: `visua-probe [--timeout SECONDS] [--watch SECONDS]`. Defaults: timeout 20, watch 0. Read them from `CommandLine.arguments` by hand.
Output: one JSON object per line on stdout, keys sorted (`JSONSerialization` with `.sortedKeys`). Call `setvbuf(stdout, nil, _IOLBF, 0)` first so lines appear at once when stdout is a pipe.
Steps:
 1. env = ProcessInfo.processInfo.environment; home = NSHomeDirectory(). lll = Discovery.locateLLL(environment: env); if nil print {"type":"error","message":"lll not found"} and exit(1).
 2. builder = LLLCommandBuilder(executable: lll, baseEnvironment: env, home: home). urls = Discovery.serverURLs(environment: env, home: home). servers = await Discovery.boards(urls: urls, builder: builder).
 3. For each server print {"type":"server","url":…,"ok":true,"teams":[team keys]} or {"type":"server","url":…,"ok":false,"exitCode":…,"reason":<diagnostic reason or "">}.
 4. Create one BoardSession per board (all servers' `boards`), call start() on each.
 5. Wait until no session's `state.connection` is `.connecting`, or until the timeout: a loop with `try? await Task.sleep(nanoseconds: 50_000_000)`. (Polling is fine here: this is a test tool. The app will observe state instead.)
 6. Print one line per board:
    {"type":"board","url":…,"team":…,"connection":"connecting"|"live"|"reconnecting"|"offline"|"needsLogin","issues":<state.issues.count>,"inProgress":…,"inReview":…,"waitingForMe":…,"activeBots":[names],"me":<state.me?.name or "">}
    The four numbers and activeBots come from `sidebarSummary(session.state)`.
 7. If --watch N > 0: for N seconds, every 100 ms, build each board's line again; print it when it differs from the last line printed for that board.
 8. Call stop() on every session, then exit(0).
`main` is already `@MainActor` and `async`, so you can use BoardSession directly.

Try it by hand as you go (the machine's own login is the human "dan"; do NOT source agent-inkling.env when running the probe):
  swift build && .build/debug/visua-probe | jq -c .
You should see a server line, then a VIS board and a FIX board, both "live".

Your call (decide and move on): private helpers, the probe's internal structure, extra tests in NEW files.

Not in this task: the app, UI, persistence of the board list, hiding or reordering boards. Ideas go under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-11.
2. Part A. `swift test --filter AcceptanceDiscovery`. Commit when green.
3. Part B steps 1 to 6 and 8. `swift build && .build/debug/visua-probe | jq -c .` Commit when it shows both boards live.
4. Part B step 7. Check by hand: run `.build/debug/visua-probe --watch 8 | jq -c 'select(.type=="board")|[.team,.issues]'` in the background, and while it runs create and then delete an issue in team FIX (`. ./agent-inkling.env; lll issue create "probe test" --team FIX --json | jq -r .key`, then `lll issue delete KEY --team FIX --yes`). The FIX line should print again with the count up by one, then back. Commit.
5. `scripts/gate.sh 008` must end with GATE-008-PASSED. It runs the real-lll checks itself (and creates and deletes one issue in team FIX). Then finish as PROTOCOL.md says.

If the probe shows a board that never leaves "connecting", or "offline" against the live server, that is a real finding about BoardSession or the invocation: do not paper over it in the probe. Show the probe output and the stderr of `lll --json-errors watch --json --activity --team VIS` run by hand, and ask the director.
```

## Review notes (director)
- 2026-12-05: accepted at e0dd503. Gate passed first run, about two minutes, no questions. First proof against the real lll CLI: probe reports VIS and FIX live with the CLI's own issue counts and me = dan; under --watch the FIX count went 6, 7, 6 as the gate created and deleted an issue. Decision D4 (refetch on event) works end to end.
- The screen cannot be captured from this session (no screen-recording permission), so task 010 adds a self-rendered window snapshot for director review.
