# 014: search, keyboard navigation, board order

Status: accepted · lll issue VIS-14 · review notes at the bottom

## Goal
⌘K opens a search over the selected board; ⌘↑/⌘↓ move between boards; boards can be moved up and down in the sidebar and the order is remembered.

## Context the worker needs
- Stubs: `Sources/LLLCore/Ordering.swift`, `Sources/LLLClient/SearchModel.swift`. Tests: `Tests/LLLCoreTests/AcceptanceOrderingTests.swift`, `Tests/LLLClientTests/AcceptanceSearchTests.swift`.
- `Sources/LLLClient/Workbench.swift` (`sorted`, `config.boardOrder`, how task 013 persists config), `Sources/LLLCore/AppConfig.swift`, `docs/DESIGN.md`, the views in `Sources/VisuaLLL/`.

## Priorities (in order)
1. Acceptance tests pass unchanged; views stay views.
2. Search, keyboard and ordering work and the order survives a restart.
3. Same visual language (docs/DESIGN.md).

## Latitude
Search panel layout and look, file split, private names.

## APIs to use
`Task.sleep(nanoseconds:)` + a generation counter for the debounce (as IssueDetailModel does), `.sheet` or an overlay for the search panel, `TextField` with `.onSubmit`, `@FocusState`, `.keyboardShortcut("k", modifiers: .command)`, `.keyboardShortcut(.upArrow, modifiers: .command)`, `.contextMenu`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
  echo "$out" | grep -Eq 'Suite "?AcceptanceOrdering"? passed' || { echo "run $i: AcceptanceOrdering did not pass"; exit 1; }
  echo "$out" | grep -Eq 'Suite "?AcceptanceSearch"? passed' || { echo "run $i: AcceptanceSearch did not pass"; exit 1; }
  if echo "$out" | grep -Eq '✘|failed after'; then echo "run $i: some suite failed"; exit 1; fi
done
echo "$out" | tail -1
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md docs Sources/VisuaProbe"
if ! git diff --quiet task-014-base HEAD -- $protected; then echo "protected files changed since task-014-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import WebKit|WKWebView|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "not allowed in the app"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|contentsOfFile|JSONDecoder|LLLJSON|Timer|DispatchQueue' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
grep -rq 'orderBoards' Sources/LLLClient || { echo "Workbench.sorted must use orderBoards"; exit 1; }
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
mkdir -p .runs; rm -f .runs/014-search.png
.build/debug/VisuaLLL --snapshot "$PWD/.runs/014-search.png" --snapshot-after 7 --snapshot-search decision & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap || { echo "snapshot run did not exit 0"; exit 1; }
kill $killer 2>/dev/null || true
test "$(stat -f %z .runs/014-search.png)" -gt 30000 || { echo "snapshot missing or too small"; exit 1; }
sleep 1
if pgrep -f 'lll --json-errors watch' >/dev/null; then echo "leftover lll watch children"; exit 1; fi
echo GATE-014-PASSED
```
For review: `.runs/014-search.png` (search panel open with hits for "decision" on the VIS board).

## Worker prompt (paste into opencode2)

```text
You are implementing task 014 of visua-lll: search, keyboard navigation and board order. Follow tasks/PROTOCOL.md. Your lll issue is VIS-14.

Read: tasks/014-search-keyboard-order.md; the stubs Sources/LLLCore/Ordering.swift and Sources/LLLClient/SearchModel.swift; the two acceptance tests named in the task file; Sources/LLLClient/Workbench.swift and Sources/LLLCore/AppConfig.swift (task 013 added config persistence and hiding: reuse how it saves); docs/DESIGN.md; the views in Sources/VisuaLLL/. Do not edit acceptance tests, fixtures, docs, scripts or the stub signatures.

Shell note: single-quote `lll issue comment` text; no backticks inside it.

What matters most: 1) the acceptance tests pass and views stay views (same forbidden list as before); 2) the features work and the order survives a restart; 3) docs/DESIGN.md look.

Logic (you have passed every logic gate so far; the tests say exactly what is wanted):
- Ordering.swift: implement orderBoards and moving.
- SearchModel: debounce with a generation counter and Task.sleep, like IssueDetailModel's guard. update() sets query synchronously; an all-whitespace query clears hits and failure immediately.
- Workbench: `sorted` = the current automatic order passed through `orderBoards(automatic:manual: config.boardOrder)`. Add `public func move(boardID: String, by step: Int)`: compute `moving(boardID, by: step, in: sorted.map(\.id))`, store it as config.boardOrder, save it the same way task 013 saves config. Add `public func resetOrder()` that clears boardOrder and saves.

Views:
- ⌘K opens a search panel (a sheet or an overlay near the top, about 560 wide) for the selected board: a TextField focused on open (@FocusState), results below as rows: kind symbol, group (issue key or doc slug, monospaced), title, state, and the first snippet line in muted caption. Return or click on an issue hit closes the panel and opens that issue in the detail panel (task 012). A doc hit opens the detail panel of the first issue that links it if you can find one cheaply; otherwise just shows the doc body in the panel (BoardClient.docBody) — your call. Esc closes. Create one SearchModel per open panel with the selected entry's session.client.
- ⌘↑ / ⌘↓ select the previous / next board in `workbench.sorted`.
- Sidebar row context menu: "Move Up", "Move Down", "Reset Order" (plus the Hide item task 013 added, if any).
- Snapshot mode: add `--snapshot-search TEXT`: opens the search panel on the VIS board with that query typed in, then photographs after the delay.

Steps (each ends with a command you run and show): 1) NOTES.md plan, claim VIS-14. 2) Ordering + SearchModel + Workbench move/resetOrder; `swift test`; commit. 3) Views; `swift build`; the snapshot from the Acceptance block by hand; commit. 4) `scripts/gate.sh 014` → GATE-014-PASSED; finish per PROTOCOL.md (list what you could not verify).

Not in this task: arrow-key navigation inside board columns, drag and drop, search across all boards. Ideas under "Later" in NOTES.md.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted at d6a5e50, first run, via the queue. Search snapshot: panel over the board with issue and comment hits for "decision". Note: rerunning gate 014 after 015 fails by design (015 adds scripts/), so review each queued task against its own status file.
