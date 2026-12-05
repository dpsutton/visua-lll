# 012: attention view, activity view, issue detail

Status: accepted · lll issue VIS-13 · review notes at the bottom

## Goal
The three remaining read views: "Attention" (what is waiting for me, what is mine, which bots are working), "Activity" (the live event feed in plain sentences), and an issue detail panel (description, comments, linked docs) that opens from any card.

## Context the worker needs
- Stubs with `fatalError("task 012")`: `Sources/LLLCore/Describe.swift`, `Sources/LLLClient/IssueDetailModel.swift`.
- Director-owned tests: `Tests/LLLCoreTests/AcceptanceDescribeTests.swift`, `Tests/LLLClientTests/AcceptanceIssueDetailTests.swift`.
- `docs/DESIGN.md` (style; follow it for all new views) and the current views in `Sources/VisuaLLL/`.
- Existing pieces to use: `attention(_:)`, `BotActivity`, `state.activity`, `BoardClient`, `children(of:in:)`, `isBlocked`.

## Priorities (in order)
1. The acceptance tests pass unchanged; views stay views.
2. The three views show correct data and update live.
3. Same visual language as the board (docs/DESIGN.md). Plain and readable beats clever.

## Latitude
Layout details of the three views within the structure given, symbols, file split, private names.

## APIs to use
`Picker` with `.pickerStyle(.segmented)`, `ScrollView` + `LazyVStack`, `AttributedString(markdown:options:)` with `.init(interpretedSyntax: .inlineOnlyPreservingWhitespace)`, `Text(_: AttributedString)`, `.textSelection(.enabled)`, `.task(id:)`, `.onChange(of:)`, `Date.formatted(date:time:)`, `RelativeDateTimeFormatter` or `Text(date, style: .relative)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
  for s in AcceptanceDescribe AcceptanceIssueDetail AcceptanceWorkbench AcceptanceDiscovery AcceptanceBoardClient AcceptanceBoardSession AcceptanceRunner AcceptanceWatchProcess AcceptanceWatchStatus AcceptanceDerived AcceptanceInvocation AcceptanceReducer AcceptanceDecoding; do echo "$out" | grep -Eq "Suite \"?$s\"? passed" || { echo "run $i: suite $s did not pass"; exit 1; }; done
done
echo "$out" | tail -1
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md docs Sources/VisuaProbe"
if ! git diff --quiet task-012-base HEAD -- $protected; then echo "protected files changed since task-012-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import WebKit|WKWebView|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "not allowed in the app"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|contentsOfFile|JSONDecoder|LLLJSON|Timer|DispatchQueue' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit)' Sources/LLLCore Sources/LLLClient; then echo "no UI imports in the libraries"; exit 1; fi
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
mkdir -p .runs
shot() { # name, extra args…
  name=$1; shift; rm -f ".runs/012-$name.png"
  .build/debug/VisuaLLL --snapshot "$PWD/.runs/012-$name.png" --snapshot-after 6 "$@" & ap=$!
  ( sleep 25; kill $ap 2>/dev/null ) & killer=$!
  wait $ap || { echo "snapshot $name did not exit 0"; exit 1; }
  kill $killer 2>/dev/null || true
  test "$(stat -f %z ".runs/012-$name.png")" -gt 30000 || { echo "snapshot $name missing or too small"; exit 1; }
}
shot board
shot attention --snapshot-mode attention
shot activity --snapshot-mode activity
shot detail --snapshot-issue VIS-12
# the four pictures must differ from each other
[ "$(md5 -q .runs/012-board.png .runs/012-attention.png .runs/012-activity.png .runs/012-detail.png | sort -u | wc -l | tr -d ' ')" = 4 ] || { echo "snapshots are identical: modes or detail not rendering"; exit 1; }
sleep 1
if pgrep -f 'lll --json-errors watch' >/dev/null; then echo "leftover lll watch children"; exit 1; fi
echo GATE-012-PASSED
```
For the director and Dan to look at: the four PNGs in `.runs/012-*.png`, then `swift run VisuaLLL`: switch modes, click a card, see comments; make a change with the CLI and watch Activity update.

## Worker prompt (paste into opencode2)

```text
You are implementing task 012 of visua-lll: the Attention view, the Activity view and the issue detail panel. Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-13.

Then read: tasks/012-attention-activity-detail.md; the stubs Sources/LLLCore/Describe.swift and Sources/LLLClient/IssueDetailModel.swift; the director-owned tests Tests/LLLCoreTests/AcceptanceDescribeTests.swift and Tests/LLLClientTests/AcceptanceIssueDetailTests.swift; docs/DESIGN.md; every file in Sources/VisuaLLL/; and skim Sources/LLLCore/Derived.swift (attention, BotActivity, children, isBlocked) and Sources/LLLClient/BoardClient.swift. You may not edit acceptance tests, fixtures/, Package.swift, docs/, or the public names and signatures in the stubs.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

What matters most, in order:
1. The acceptance tests pass unchanged, and views stay views (the same forbidden list as before: no Process, LLLRunner, WatchProcess, FileManager, JSONDecoder, LLLJSON, Timer, DispatchQueue, NavigationSplitView or List( in Sources/VisuaLLL).
2. The three views show correct data and update live.
3. The same visual language as the board: docs/DESIGN.md palette, 1 pt Palette.line borders, panel cards, muted captions.

Part A (pure): describe(_:) in Sources/LLLCore/Describe.swift. The exact strings are in AcceptanceDescribeTests.swift. Rules:
- topic "issues":
    create: `created “TITLE”` where TITLE is the string in changes["title"].to; just `created` when there is none
    delete: `deleted “TITLE”` from changes["title"].from; just `deleted` when there is none
    update: one phrase per changed field, fields in alphabetical order, joined by ", ":
        state     `state: FROM → TO`
        priority  `priority: FROM → TO` with numbers mapped 0 none, 1 urgent, 2 high, 3 medium, 4 low
        title     `renamed to “TO”`
        any other field  `FIELD changed`
      no changes at all: `changed`
- topic "comments": create: `commented: LINE` where LINE is the first line of changes["body"].to, cut to 80 characters with "…" appended when it was longer; `commented` when there is no body. update: `edited a comment`. delete: `deleted a comment`.
- topic "claims": create `claimed`; update `renewed the claim`; delete `released the claim`.
- anything else: `TOPIC ACTION` (for example `evidence create`).
The quotes are the curly ones “ ” (U+201C, U+201D) and the arrow is → (U+2192): copy them from the test file. `JSONValue` is an enum; write a small private helper that gives the String of a `.string` case and the Int of a `.number` case.

Part B: IssueDetailModel in Sources/LLLClient/IssueDetailModel.swift (everything is @MainActor).
- Add a private `var generation = 0` (@ObservationIgnored).
- show(key:): `generation += 1; let mine = generation`; set `self.key = key`; clear docBodies. If key is nil: phase = .idle; return. Otherwise phase = .loading; `let result = await client.issueDetail(key: key)`; then `guard mine == generation else { return }` (a newer show() has taken over; drop this result); set phase from the result: `.success(let d?)` -> .loaded(d); `.success(nil)` -> .gone; `.failure(let f)` -> .failed(f).
- reload(): if key is nil return. Same fetch, without setting .loading and without clearing docBodies; `let mine = generation` before the await and the same guard after it.
- loadDoc(slug:): `if case .success(let body) = await client.docBody(slug: slug) { docBodies[slug] = body }`.

Part C: the views (Sources/VisuaLLL).
1. Mode switch. In the detail header (right side of the board name line) add a segmented `Picker` with three modes: Board, Attention, Activity. Keep the mode in `@State` in the root view (one mode for the window, not per board). Menu commands with shortcuts ⌥⌘1, ⌥⌘2, ⌥⌘3 select them.
2. AttentionView (reads `attention(entry.session.state)`): three sections, each with a DESIGN.md-style section label and count:
   - "WAITING FOR ME": the `waiting` issues as rows (the same IssueCard, or a compact row; your call)
   - "MINE": the `mine` issues
   - "BOTS WORKING NOW": one row per `BotActivity`: bot name, the agent label when not empty, then the issue key (monospaced) and title; a small "mine" capsule when `mine` is true
   An empty section shows one muted line ("Nothing waiting", "Nothing assigned", "No bots holding claims").
3. ActivityView (reads `entry.session.state.activity`, already newest first): a `ScrollView` + `LazyVStack` of rows: the time (`event.created`, hours:minutes:seconds, monospaced digits, muted), the issue key (monospaced), `describe(event)`, and the author name right-aligned in muted text (with the agent label in parentheses when not empty). When the list is empty: a muted line "No activity since the app started. Changes appear here as they happen."
4. Issue detail panel. Clicking an IssueCard, an attention row or an activity row selects that issue key (`@State var selectedIssueKey: String?` in the root view). When it is not nil, show a panel 420 wide on the right edge of the detail area (inside the HStack, after a 1 pt Palette.line rule; the board keeps the remaining width), with a close button (and Esc closes it: `.keyboardShortcut(.cancelAction)` on the close button).
   - The root view owns `@State private var detailModel: IssueDetailModel?`; create one per selected board with that entry's `session.client` (recreate it when the selected board changes), and call `await detailModel.show(key: selectedIssueKey)` from `.task(id: selectedIssueKey)`.
   - Live refresh: when the selected issue's `lastActivity` in `entry.session.state.issues` changes, call `await detailModel.reload()` (`.onChange(of:)` on that date, starting a Task).
   - Panel content by phase: .loading a muted "Loading…"; .gone "This issue no longer exists."; .failed "Could not load: <diagnostic reason or exit code>"; .loaded:
       header: key (monospaced, muted), state name, priority mark; title in .title3 semibold
       meta lines in caption/muted: assignee, creator, labels, project, claim holder and agent, "blocked by" keys from `blockedByRefs`, children from `children(of:in:)` as "KEY title" lines
       description rendered as Markdown
       "COMMENTS n": each comment in a panel card: author name, a relative time, then the body as Markdown; comments with `serverRecord` true in muted italic
       "DOCS n": docs then findings, each a row with kind and title; clicking a row calls `await detailModel.loadDoc(slug:)` and shows `docBodies[slug]` as Markdown under the row
   - Markdown: `(try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)`, shown with `Text(...)` and `.textSelection(.enabled)`. Inline-only on purpose: it keeps line breaks and never fails on odd input.
5. Two fixes from the director's review of the task 011 snapshot:
   - the vertical rule between sidebar and detail renders as a bright white line: it must be `Palette.line` (white at 8 % opacity), 1 pt wide. Find why it is bright (for example a Divider or a white fill) and fix it.
   - the footer rule in the sidebar stops halfway across: make it span the sidebar's content width.
6. Snapshot mode: add two optional arguments, read from CommandLine.arguments by hand as before:
   - `--snapshot-mode board|attention|activity` selects that mode before the picture is taken
   - `--snapshot-issue KEY` opens the detail panel for that issue key (on the VIS board, which snapshot mode already selects)
   Snapshot.swift may keep its parsing; pass the values into the root view's state at start.

Check yourself as you go (do NOT source agent-inkling.env for the app):
  swift build && for m in board attention activity; do .build/debug/VisuaLLL --snapshot "$PWD/.runs/try-$m.png" --snapshot-after 6 --snapshot-mode $m; done; .build/debug/VisuaLLL --snapshot "$PWD/.runs/try-detail.png" --snapshot-after 6 --snapshot-issue VIS-12; md5 -q .runs/try-*.png
Four different checksums mean four different pictures. (The activity feed is empty at launch unless something changes on the board during those six seconds; the empty-state line still makes the picture differ.)

Your call (decide and move on): layout details, symbols, file split (suggested: AttentionView.swift, ActivityView.swift, IssueDetailPanel.swift, Markdown.swift), private names.

Not in this task: search, hiding or reordering boards, writing to lll (no claim, comment or close buttons: the app is read-only, decision D10), notifications, block-level Markdown rendering. Ideas go under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-13.
2. Part A. `swift test --filter AcceptanceDescribe`. Commit when green.
3. Part B. `swift test --filter AcceptanceIssueDetail`. Commit when green.
4. Mode switch + AttentionView + ActivityView + the two fixes. `swift build`; snapshots for the three modes. Commit.
5. Issue detail panel + snapshot arguments. `swift build`; detail snapshot. Commit.
6. `scripts/gate.sh 012` must end with GATE-012-PASSED. Then finish as PROTOCOL.md says, ending with what you could not verify (everything visual, and click behaviour).

A SwiftUI "unable to type-check this expression in reasonable time" error: split the body into smaller computed properties or subviews. Any compile error that survives two attempts: ask the director with the exact error.
```

## Review notes (director)
- 2026-12-05: accepted at e8e3b8b after one correction. First run ended with the detail panel unfinished; second run finished it, but its gate failed once more because the board and activity snapshots came out identical. Orchestrator reran the gate: passed, four distinct pictures. Likely a timing flake in snapshot mode; watch for it in later UI gates.
- Snapshots reviewed: dark detail panel with comments (server-written ones in italic), modes switch, activity empty state. Relative times read "40 min, 23 sec": verbose but fine.
