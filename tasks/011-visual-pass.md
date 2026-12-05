# 011: visual pass (dark, mb-env Workbench style)

Status: accepted · lll issue VIS-19 · review notes at the bottom

## Goal
The window looks like `docs/DESIGN.md`: dark only, a roomy fixed-width custom sidebar, bordered panel cards. No behaviour changes.

## Context the worker needs
- `docs/DESIGN.md` (the specification for this task; read all of it) and `docs/DECISIONS.md` D11.
- The current views in `Sources/VisuaLLL/` (task 010).
- Dan's feedback on the task 010 window: "sidebar little cramped" (board names were truncated to one letter) and "accelerate a dark mode".

## Priorities (in order)
1. Follow `docs/DESIGN.md`: palette values exactly, the layout structure as described.
2. Nothing that worked stops working: selection, ⌘1–9, ⌘R, Dock badge, banners, snapshot mode, live updates.
3. Views stay views (same restrictions as task 010).

## Latitude
Anything DESIGN.md does not pin: exact paddings within a few points, symbol choices, hover effects, how views are split into files.

## APIs to use
`HStack(spacing: 0)`, `ScrollView` + `VStack`/`LazyVStack`, `Button` with `.buttonStyle(.plain)`, `RoundedRectangle(cornerRadius:)` with `.fill` / `.strokeBorder`, `.background(_:)`, `.preferredColorScheme(.dark)`, `.windowStyle(.hiddenTitleBar)`, `.frame(minWidth:minHeight:)`, `.tracking(_:)`, `.lineLimit(_:)`, `.fixedSize(horizontal: false, vertical: true)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
echo "$out" | tail -1
protected="Package.swift fixtures Tests scripts tasks/PROTOCOL.md Sources/LLLCore Sources/LLLClient Sources/VisuaProbe docs"
if ! git diff --quiet task-011-base HEAD -- $protected; then echo "protected files changed since task-011-base (this task touches Sources/VisuaLLL only)"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'import WebKit|WKWebView|fatalError' Sources/VisuaLLL; then echo "not allowed"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|contentsOfFile|JSONDecoder|LLLJSON|Timer|DispatchQueue' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
if grep -rnE 'NavigationSplitView|List\(' Sources/VisuaLLL; then echo "DESIGN.md: no NavigationSplitView and no List"; exit 1; fi
grep -rq 'preferredColorScheme(.dark)' Sources/VisuaLLL || { echo "missing .preferredColorScheme(.dark)"; exit 1; }
grep -rq 'hiddenTitleBar' Sources/VisuaLLL || { echo "missing .windowStyle(.hiddenTitleBar)"; exit 1; }
for v in 'red: 0.075, green: 0.086, blue: 0.105' 'red: 0.060, green: 0.069, blue: 0.085' 'red: 0.105, green: 0.120, blue: 0.143' 'red: 0.47, green: 0.84, blue: 0.73' 'red: 0.55, green: 0.60, blue: 0.66'; do grep -rqF "$v" Sources/VisuaLLL || { echo "Palette value missing: $v"; exit 1; }; done
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
mkdir -p .runs; rm -f .runs/011-board.png
.build/debug/VisuaLLL --snapshot "$PWD/.runs/011-board.png" --snapshot-after 6 & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap || { echo "snapshot run did not exit 0"; exit 1; }
kill $killer 2>/dev/null || true
test "$(stat -f %z .runs/011-board.png)" -gt 30000 || { echo "snapshot missing or too small"; exit 1; }
# the picture must be dark: the window averaged to one pixel; 3 of its 4 bytes (colour channels, plus alpha or padding) below 70
sips -z 1 1 -s format bmp .runs/011-board.png --out .runs/011-px.bmp >/dev/null 2>&1
px=$(xxd -s -4 -l 4 -p .runs/011-px.bmp); echo "average pixel bytes: $px"
dark=0; for i in 0 2 4 6; do [ $((16#${px:$i:2})) -lt 70 ] && dark=$((dark+1)); done
[ $dark -ge 3 ] || { echo "snapshot is not dark (need 3 of the 4 pixel bytes below 0x46)"; exit 1; }
sleep 1
if pgrep -f 'lll --json-errors watch' >/dev/null; then echo "leftover lll watch children"; exit 1; fi
echo GATE-011-PASSED
```
For the director and Dan to look at: `.runs/011-board.png`, then `swift run VisuaLLL`: full board names in the sidebar, nothing truncated to a letter; dark throughout including the title bar area; selection, ⌘1/⌘2 and the Dock badge still work.

## Worker prompt (paste into opencode2)

```text
You are implementing task 011 of visua-lll: a visual pass over the app so it matches docs/DESIGN.md (dark only, in the style of Dan's mb-env Workbench). Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-19.

Then read: tasks/011-visual-pass.md; ALL of docs/DESIGN.md (it is the specification: palette, window, sidebar, detail, cards); docs/DECISIONS.md D11; and every file in Sources/VisuaLLL/. You edit files in Sources/VisuaLLL/ only. Everything else is protected in this task (the gate checks), including docs/.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

Background: Dan ran the task 010 window and said "looking great! sidebar little cramped. probably want to accelerate a dark mode". In his screenshot the sidebar rows showed one letter of each board name. DESIGN.md is the answer to that.

What matters most, in order:
1. Follow docs/DESIGN.md. Copy the `Palette` enum from it character for character (the gate greps for the exact colour values). Use the layout structure it describes: a plain HStack with a fixed-width custom sidebar; no NavigationSplitView and no List anywhere in the app (the gate greps for those too).
2. Nothing that works stops working: selecting a board, the ⌘1–9 and ⌘R commands, the Dock badge, the needs-login and offline banners, live updates, and snapshot mode (it must still write the PNG and exit 0; it selects the VIS board).
3. Views stay views: the same forbidden list as task 010 applies (no Process, LLLRunner, WatchProcess, FileManager, JSONDecoder, LLLJSON, Timer, DispatchQueue in Sources/VisuaLLL).

Concrete changes, in the order to make them:
a. Add Sources/VisuaLLL/Palette.swift with the enum from DESIGN.md plus `static let text = Color.white.opacity(0.92)`.
b. Root view: replace NavigationSplitView with `HStack(spacing: 0) { SidebarView(…).frame(width: 264); Rectangle().fill(Palette.line).frame(width: 1); detail.frame(maxWidth: .infinity, maxHeight: .infinity).background(Palette.canvas) }`, then `.preferredColorScheme(.dark)`, `.frame(minWidth: 1060, minHeight: 660)`, `.ignoresSafeArea()` if content does not reach the top edge. On the WindowGroup: `.windowStyle(.hiddenTitleBar)` and `.defaultSize(width: 1280, height: 800)`.
c. SidebarView: rebuild as described in DESIGN.md "Sidebar": header, section label with count, rows as plain Buttons in a ScrollView, footer. Selection is still the same binding; a row's Button sets it. The board name must be readable in full: `.lineLimit(2)` and `.fixedSize(horizontal: false, vertical: true)`, and the name is the first thing in the row to get space (give the trailing dot or badge a fixed size, let the middle column take `.frame(maxWidth: .infinity, alignment: .leading)`).
   Row data comes from `sidebarSummary(entry.session.state)` and `entry.session.state.connection`, as now. Show `entry.name`; when the name differs from the team key, the key may follow in muted text, otherwise show the name once (task 010 showed "VIS VIS").
d. BoardView and IssueCard: restyle per DESIGN.md "Detail". Keep all the information the cards show now.
e. Banners per DESIGN.md.

Check yourself as you go. You cannot see the window, but the app can photograph itself, and you can measure the photograph:
  swift build && .build/debug/VisuaLLL --snapshot "$PWD/.runs/try.png" --snapshot-after 6 && sips -g pixelWidth -g pixelHeight .runs/try.png
  sips -z 1 1 -s format bmp .runs/try.png --out .runs/try.bmp >/dev/null && xxd -s -4 -l 4 -p .runs/try.bmp
The second command prints the window averaged down to one pixel, as four hex bytes (three colour channels plus one alpha or padding byte). For a dark window at least three of them are well below 46 (hex); the task 010 window gave e7e0e053. Do NOT source agent-inkling.env for the app (it must use the machine's own login).

Your call (decide and move on): anything DESIGN.md does not pin: paddings within a few points, symbols, hover effects, file split.

Not in this task: new features, attention or activity views, issue detail, search, a light theme, a settings screen. No changes outside Sources/VisuaLLL. Ideas go under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-19.
2. Changes a and b. `swift build`; snapshot; average colour. Commit.
3. Change c. `swift build`; snapshot. Commit.
4. Changes d and e. `swift build`; snapshot. Commit.
5. `scripts/gate.sh 011` must end with GATE-011-PASSED. Then finish as PROTOCOL.md says, ending with what you could not verify (how it actually looks).

A SwiftUI "unable to type-check this expression in reasonable time" error: split the body into smaller computed properties or subviews. Any compile error that survives two attempts: ask the director with the exact error.
```

## Review notes (director)
- 2026-12-05: accepted at b26f5cb. Gate passed first run, about six minutes, no questions. Director viewed `.runs/011-board.png`: matches DESIGN.md (wide sidebar with full names, counts, bot line, mint badges; dark canvas; panel cards; blocked lock on VIS-17).
- Defects seen in the snapshot, carried into task 012: the sidebar/detail rule is bright white instead of Palette.line; the sidebar footer rule stops halfway.
- Observation: five 280 pt columns do not fit a 1280 pt window, so In Review and Done need a horizontal scroll. Consider narrower or flexible columns later.
