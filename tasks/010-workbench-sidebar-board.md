# 010: Workbench, live sidebar and board view

Status: accepted · lll issue VIS-12 · review notes at the bottom

## Goal
The app shows real boards. A sidebar lists every discovered board with a live dot and counts; selecting one shows its issues in columns by state. The Dock badge shows the total waiting for me. The app can render its own window to a PNG so the result can be reviewed without a person at the screen.

## Context the worker needs
- Stub with `fatalError("task 010")`: `Sources/LLLClient/Workbench.swift`. Director-owned test: `Tests/LLLClientTests/AcceptanceWorkbenchTests.swift`.
- Existing app file: `Sources/VisuaLLL/VisuaLLLApp.swift` (replace its placeholder content).
- Existing pieces to use: `Discovery`, `BoardSession`, `sidebarSummary`, `columns`, `isBlocked`, `LLLCommandBuilder`.
- `docs/ARCHITECTURE.md` section "Views"; `docs/PLAN.md` sections "Layout" and "Views" for intent.

## Priorities (in order)
1. `Workbench` passes its acceptance test; the app target contains views only (no process, file or lll logic).
2. The window shows correct live data from the real boards: sidebar rows and board columns.
3. Looks tidy and native: system fonts and colours, light and dark both readable. Plain beats fancy.

## Latitude
Visual design within the structure given (spacing, exact colours, SF Symbols, card layout), how views are split into files, private helper names.

## APIs to use
`@Observable` models read directly in views; `@State`; `NavigationSplitView`; `List(selection:)`; `ScrollView(.horizontal)`; `LazyVStack`; `Label`; `Image(systemName:)`; `.keyboardShortcut`; `.badge`; `@Environment(\.scenePhase)`; `NSApp.dockTile.badgeLabel`; `NSView.bitmapImageRepForCachingDisplay(in:)` + `cacheDisplay(in:to:)`; `NSBitmapImageRep.representation(using: .png, properties: [:])`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
  for s in AcceptanceWorkbench AcceptanceDiscovery AcceptanceBoardClient AcceptanceBoardSession AcceptanceRunner AcceptanceWatchProcess AcceptanceWatchStatus AcceptanceDerived AcceptanceInvocation AcceptanceReducer AcceptanceDecoding; do echo "$out" | grep -Eq "Suite \"?$s\"? passed" || { echo "run $i: suite $s did not pass"; exit 1; }; done
done
echo "$out" | tail -1
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md"
if ! git diff --quiet task-010-base HEAD -- $protected; then echo "protected files changed since task-010-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import WebKit|WKWebView' Sources; then echo "no WebKit"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|contentsOfFile|JSONDecoder|LLLJSON|Timer|DispatchQueue' Sources/VisuaLLL; then echo "the app target renders only: that logic belongs in LLLClient or LLLCore"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit)' Sources/LLLCore Sources/LLLClient; then echo "no UI imports in the libraries"; exit 1; fi
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
mkdir -p .runs; rm -f .runs/010-board.png
.build/debug/VisuaLLL --snapshot "$PWD/.runs/010-board.png" --snapshot-after 6 & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap || { echo "snapshot run did not exit 0"; exit 1; }
kill $killer 2>/dev/null || true
test "$(stat -f %z .runs/010-board.png)" -gt 30000 || { echo "snapshot missing or too small"; exit 1; }
sips -g pixelWidth .runs/010-board.png | tail -1
sleep 1
if pgrep -f 'lll --json-errors watch' >/dev/null; then echo "leftover lll watch children after the app exited"; exit 1; fi
echo GATE-010-PASSED
```
For the director (and Dan) to look at: `.runs/010-board.png`; then `swift run VisuaLLL` by hand: sidebar rows live, counts match the board, clicking a board switches the columns, ⌘1/⌘2 switch boards, Dock badge shows the waiting total.

## Worker prompt (paste into opencode2)

```text
You are implementing task 010 of visua-lll: the Workbench model and the first real views (live sidebar, board columns). Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-12.

Then read: tasks/010-workbench-sidebar-board.md; the stub Sources/LLLClient/Workbench.swift; the director-owned test Tests/LLLClientTests/AcceptanceWorkbenchTests.swift; Sources/VisuaLLL/VisuaLLLApp.swift (the placeholder you will replace); and skim what you will call: Sources/LLLClient/Discovery.swift, Sources/LLLClient/BoardSession.swift, Sources/LLLCore/Derived.swift, Sources/LLLCore/Issue.swift. You may not edit acceptance tests, fixtures/, Package.swift, or the public names and signatures in Workbench.swift.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

What matters most, in order:
1. Workbench passes its acceptance test, and the app target contains views only. The gate greps Sources/VisuaLLL and fails on Process(, LLLRunner, WatchProcess, FileManager, JSONDecoder, LLLJSON, Timer or DispatchQueue there. Views read models; they do not fetch.
2. The window shows correct live data from the real boards.
3. Tidy and native: system fonts and semantic colours (.primary, .secondary, Color(nsColor: .controlBackgroundColor)), readable in light and dark. Plain beats fancy. Visual details are your call.

Part A: Sources/LLLClient/Workbench.swift (logic; tested with the fake lll)
- refresh(): if isRefreshing return. Set isRefreshing. 
    builder = builderOverride ?? (Discovery.locateLLL(environment:) gives the path; none: set hasRefreshed, clear isRefreshing, return). lllPath = the builder's executable.
    urls = urlsOverride ?? Discovery.serverURLs(environment:home:).
    servers = await Discovery.boards(urls:builder:).
    Reconcile, keeping discovery order (server order, then team order):
      for each server WITHOUT failure, for each non-archived team: keep the existing Entry with that id if there is one (update its name), else create BoardSession(board:builder:), call start(), and add an Entry. name = team.name, or team.key when the name is empty.
      an existing entry whose server answered without failure but no longer lists it: stop() its session and drop it.
      an existing entry whose server FAILED this time (or is no longer in urls): keep it as it is.
    Set hasRefreshed, clear isRefreshing.
- sorted: entries ordered by sidebarSummary(session.state).waitingForMe descending, then lastActivity newest first (nil last), then name ascending.
- totalWaiting: sum of sidebarSummary(...).waitingForMe.
- retryStalled(): session.retry() for each entry whose connection is .needsLogin or .offline(_).
- stopAll(): stop() every session.

Part B: the app (Sources/VisuaLLL, views only). Suggested files: VisuaLLLApp.swift, SidebarView.swift, BoardView.swift, IssueCard.swift, Snapshot.swift. Split as you like.

App
- `@main struct VisuaLLLApp: App` holds `@State private var workbench = Workbench(environment: ProcessInfo.processInfo.environment, home: NSHomeDirectory())` and `@State private var selection: String?` (an Entry id).
- One `WindowGroup("visua-lll")` with a `NavigationSplitView { SidebarView } detail: { BoardView for the selected entry, or a placeholder }`, default size about 1200 x 760 (`.defaultSize`).
- `.task { await workbench.refresh() }`; when nothing is selected and entries exist, select the first of `workbench.sorted`.
- On `scenePhase` becoming `.active`: `Task { workbench.retryStalled(); await workbench.refresh() }`.
- Keep the existing AppDelegate (activation policy .regular). Add `applicationShouldTerminateAfterLastWindowClosed` returning true. The delegate cannot see the workbench, so stop sessions from the App instead: `.onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in workbench.stopAll() }`.
- Dock badge: `.onChange(of: workbench.totalWaiting, initial: true)` sets `NSApp.dockTile.badgeLabel` to the number as text, or nil when 0.
- Menu commands: ⌘R "Refresh Boards" calls refresh; ⌘1 … ⌘9 select the 1st … 9th entry of `workbench.sorted` (`.commands { CommandMenu("Boards") { … } }` with `.keyboardShortcut(KeyEquivalent(Character("\(n)")), modifiers: .command)`).

SidebarView (a `List(selection: $selection)` over `workbench.sorted`, tagged with entry.id)
Each row:
- a small filled circle for `entry.session.state.connection`: live = green, connecting or reconnecting = yellow, offline = red, needsLogin = orange. Give it `.help(...)` text saying which.
- the board name (entry.name) in the normal weight, and the team key in secondary colour.
- a second line in caption size, secondary colour: "<inProgress> in progress · <inReview> in review" and, when there are active bots, their names joined by ", " after a small "cpu" SF Symbol.
- trailing: when waitingForMe > 0, the number in a capsule with the accent colour.
Below or above the list (your call): when `workbench.hasRefreshed` and there are no entries, show why: lll not found (lllPath == nil), or no servers known ("Log in with lll login, or start a board with lll new"), or each failed server's URL with its diagnostic reason.

BoardView (for one Entry)
- Reads `let state = entry.session.state` and `columns(state)`.
- A header line: board name, connection text, issue count.
- A horizontal `ScrollView` of five columns, each a fixed width of about 260: a header ("Backlog", "Todo", "In Progress", "In Review", "Done" with the count), then a vertical `ScrollView` with a `LazyVStack` of IssueCard.
- When connection is .needsLogin show a banner: "Not logged in to this server. Run lll login in a terminal, then switch back here." When .offline show "Offline: <reason>. Retrying." Do not hide the last known issues.

IssueCard (one issue; a rounded rectangle with a subtle background)
- first line: emoji if any, the key in monospaced secondary text, a priority mark (1 "!!!", 2 "!!", 3 "!", 4 "·", 0 nothing; urgent in red), and a small "blocked" symbol when `isBlocked(issue, in: state)`.
- the title, up to three lines.
- last line, caption size: assignee name if any; when `issue.claim != nil` a small capsule "claimed: <holder>" plus the agent label when not empty; label names as small capsules.
- `.help(issue.title)`.

Snapshot mode (Snapshot.swift; AppKit is allowed here). This lets the director review the UI without a person at the screen.
- Command line: `VisuaLLL --snapshot /abs/path.png [--snapshot-after SECONDS]` (default 6). Parse `CommandLine.arguments` by hand.
- When `--snapshot` is given: after SECONDS (use `Task { try? await Task.sleep(nanoseconds: …) }` started from a `.task` on the root view), take the app's first window (`NSApp.windows.first { $0.isVisible }`), and render its content view to a PNG:
      guard let view = window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(2) }
      view.cacheDisplay(in: view.bounds, to: rep)
      guard let png = rep.representation(using: .png, properties: [:]) else { exit(2) }
      try png.write(to: URL(fileURLWithPath: path))
  then `workbench.stopAll()` and `exit(0)`. Any failure: exit(2).
  (`Data.write(to:)` is fine in the app target; the gate only forbids FileManager and friends.)
- In snapshot mode also select the entry whose team key is "VIS" if there is one, so the picture shows a full board.

Check it yourself as you go. You cannot see the window, but you can check the snapshot file exists and has a sensible size, and you can compare the data against the CLI:
  swift build && .build/debug/VisuaLLL --snapshot "$PWD/.runs/try.png" --snapshot-after 6; ls -la .runs/try.png; sips -g pixelWidth -g pixelHeight .runs/try.png
  .build/debug/visua-probe | jq -c 'select(.type=="board")'
Do NOT source agent-inkling.env for these two commands (the app must use the machine's own login).

Your call (decide and move on): spacing, colours, symbols, file split, private names.

Not in this task: attention view, activity view, issue detail, search, hiding or reordering boards, notifications, bundling. Put ideas under "Later" in NOTES.md. Do not add a menu bar extra.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-12.
2. Part A. `swift test --filter AcceptanceWorkbench`. Commit when green.
3. App + SidebarView with a placeholder detail. `swift build`. Launch check: `.build/debug/VisuaLLL & pid=$!; sleep 5; kill -0 $pid && echo RUNNING; kill $pid`. Commit.
4. BoardView + IssueCard. `swift build`. Commit.
5. Snapshot mode; run the snapshot command above; show the file size. Commit.
6. `scripts/gate.sh 010` must end with GATE-010-PASSED. Then finish as PROTOCOL.md says, ending with the list of what you could not verify (everything visual).

A SwiftUI compile error that survives two attempts ("unable to type-check this expression in reasonable time" is common): split the view body into smaller computed properties or subviews; if it still fails, ask the director with the exact error.
```

## Review notes (director)
- 2026-12-05: accepted at ca7e2f0. Gate passed first run, about five minutes, no questions. Dan ran it and saw the VIS board live.
- Dan's feedback: sidebar cramped (names truncated to one letter by the system sidebar), wants dark mode. Answered by docs/DESIGN.md, decision D11 and task 011.
- Self-snapshot mode works (2400 px wide PNG), so later UI tasks can be reviewed by the director.
