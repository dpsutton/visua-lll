# 018: graph and bottleneck view

Status: accepted · lll issue VIS-26 · review notes at the bottom

## Goal
A fourth window mode, "Graph": a board's open work (backlog, todo, in-progress, in-review) drawn as a layered DAG of blocked_by edges with parent edges in a lighter style, the ready frontier marked, and every node showing how many issues finishing it would free. A headline names the bottleneck ("Finishing VIS-22 frees 2 issues"). Clicking a node opens the issue detail panel.

## Context the worker needs
- Stub: `Sources/LLLCore/Graph.swift` (director-written signatures and, in the comments, the exact rules). Test: `Tests/LLLCoreTests/AcceptanceGraphTests.swift` (three small hand-worked boards: main, cycle, cascade).
- `Sources/LLLCore/Derived.swift` (`isBlocked`, `columns`, the private `priorityRank` / `byRankThenNumber` helpers), `Sources/LLLCore/IssueState.swift` (`isOpen`).
- Views: `Sources/VisuaLLL/Mode.swift`, `DetailHeader.swift`, `VisuaLLLApp.swift` (`modeContent`, the View menu), `BoardView.swift`, `IssueCard.swift`, `Palette.swift`, `Snapshot.swift`; `docs/DESIGN.md`.
- Decisions D5 (blocked status is derived; a blocker that is not on the board counts as blocking) and the planner decision below.

## Decision (planner, 2026-12-05; orchestrator: copy to docs/DECISIONS.md as D15 when applying this task)
**D15. The graph is layered by blocked_by only; parent edges are drawn, not layered.** Layer = longest path from the roots over `blocks` edges; order within a layer = priority rank then number (as `columns` sorts); cycles are broken by Kahn's algorithm with a cut at the smallest sort key, the cut edges flagged `cycle`. Why: blocked_by is the dependency the view exists to show; a parent is a grouping, and the common "epic blocked by its own subtasks" pattern would make every parent/child pair a two-cycle if both kinds moved nodes. Unblock counts: `direct` = issues for which this one is the only blocker still open; `transitive` = the cascade that follows if each freed issue is finished in turn (issues that also wait for something else never count; a missing blocker never resolves). Revisit: group children next to their parent within a layer if real boards look scattered.

## Priorities (in order)
1. The acceptance test passes unchanged; views stay views (no logic in `Sources/VisuaLLL` beyond geometry).
2. The graph is readable on the real VIS board: edges go downward, the frontier and the bottleneck are obvious, nothing overlaps.
3. `docs/DESIGN.md` look: palette, 1 pt lines, panel cards, muted captions. No gradients, shadows or animation.

## Latitude
Private names and file split; arrowhead shape; exact badge wording on nodes; legend placement; how the empty state is worded.

## APIs to use
`Canvas { context, size in … }` with `context.stroke(_:with:style:)`, `context.fill(_:with:)`, `Path` (`move(to:)`, `addCurve(to:control1:control2:)`, `addLine(to:)`, `closeSubpath()`), `StrokeStyle(lineWidth:dash:)`, `GraphicsContext.Shading.color(_:)`; `ZStack(alignment: .topLeading)` with `.offset(x:y:)` for the node views over the canvas; `ScrollView([.horizontal, .vertical])`; `Button` + `.buttonStyle(.plain)`; `Picker` `.segmented` (already there); `.help(_:)`; `Set`, `Dictionary`, `sorted(by:)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
  echo "$out" | grep -Eq 'Suite "?AcceptanceGraph"? passed' || { echo "run $i: AcceptanceGraph did not pass"; exit 1; }
  if echo "$out" | grep -Eq '✘|failed after'; then echo "run $i: some suite failed"; exit 1; fi
done
echo "$out" | tail -1
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md docs Sources/VisuaProbe"
if ! git diff --quiet task-018-base HEAD -- $protected; then echo "protected files changed since task-018-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import WebKit|WKWebView|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "not allowed in the app"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|contentsOfFile|JSONDecoder|LLLJSON|Timer|DispatchQueue' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
if grep -rnE 'blockedBy|isOpen' Sources/VisuaLLL; then echo "the graph view must read GraphModel, not derive from issues"; exit 1; fi
grep -rq 'graph(' Sources/VisuaLLL || { echo "the view must use graph(_:)"; exit 1; }
grep -rq 'bottleneckHeadline' Sources/VisuaLLL || { echo "the view must use bottleneckHeadline"; exit 1; }
grep -q 'case graph' Sources/VisuaLLL/Mode.swift || { echo "Mode.graph missing"; exit 1; }
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
before=$(pgrep -f 'lll --json-errors watch' | sort)   # watch children of apps already running (e.g. Dan's) are not ours
mkdir -p .runs
shot() { # name, extra args…
  name=$1; shift; rm -f ".runs/018-$name.png"
  .build/debug/VisuaLLL --snapshot "$PWD/.runs/018-$name.png" --snapshot-after 7 "$@" & ap=$!
  ( sleep 25; kill $ap 2>/dev/null ) & killer=$!
  wait $ap || { echo "snapshot $name did not exit 0"; exit 1; }
  kill $killer 2>/dev/null || true
  test "$(stat -f %z ".runs/018-$name.png")" -gt 30000 || { echo "snapshot $name missing or too small"; exit 1; }
}
shot board
shot graph --snapshot-mode graph
[ "$(md5 -q .runs/018-board.png .runs/018-graph.png | sort -u | wc -l | tr -d ' ')" = 2 ] || { echo "graph snapshot identical to board: mode not rendering"; exit 1; }
sleep 1
after=$(pgrep -f 'lll --json-errors watch' | sort)
if [ -n "$(comm -13 <(echo "$before") <(echo "$after"))" ]; then echo "leftover lll watch children started by this gate"; exit 1; fi
echo GATE-018-PASSED
```
For review: `.runs/018-graph.png` (the VIS board's open work: VIS-22 over VIS-23 and VIS-24; VIS-25 and VIS-26 over VIS-27; ghosts VIS-14 and VIS-17 at the top; frontier VIS-18, VIS-22, VIS-25, VIS-26 marked; headline "Finishing VIS-22 frees 2 issues"). Then `swift run VisuaLLL`: ⌥⌘4, click a node, Esc; check that edges land on the nodes they join and that nothing overlaps.

## Worker prompt (paste into opencode2)

```text
You are implementing task 018 of visua-lll: the Graph mode (layered dependency graph with the ready frontier and unblock counts). Follow tasks/PROTOCOL.md. Your lll issue is VIS-26.

Read: tasks/018-graph-view.md; the stub Sources/LLLCore/Graph.swift (its comments are the spec: read them twice); Tests/LLLCoreTests/AcceptanceGraphTests.swift; Sources/LLLCore/Derived.swift (isBlocked, columns and its two private sort helpers); docs/DESIGN.md; and in Sources/VisuaLLL: Mode.swift, DetailHeader.swift, VisuaLLLApp.swift, BoardView.swift, IssueCard.swift, Palette.swift. Do not edit the acceptance test, fixtures, docs, scripts, or the public names and signatures in the stub.

Shell note: single-quote `lll issue comment` text; no backticks inside it.

What matters most: 1) the acceptance test passes and views stay views (the usual forbidden list, plus: Sources/VisuaLLL must not mention blockedBy or isOpen; every fact comes from GraphModel); 2) the picture is readable on the real VIS board: edges downward, frontier and bottleneck obvious, nothing overlapping; 3) docs/DESIGN.md look.

Part A, logic (Sources/LLLCore/Graph.swift). The stub's comments give the algorithms step by step and the test pins every example; implement them literally, then let the test decide.
- Derived.swift's `priorityRank` and `byRankThenNumber` are private: drop the `private` so Graph.swift can reuse them (that edit is allowed). Sort key for a node: board issues by (priorityRank(priority), number); `.missing` nodes after all board issues, by id.
- Build a `[String: Issue]` of open issues and a `Set<String>` of their ids first; then nodes, then edges (dedupe blockers with a Set per issue; skip self references), then layering (Kahn with cuts, blocks edges only), then order within layers, then counts, readyCount and bottleneck. Keep each step a small private function.
- `unblockCounts` is a loop over "finished" and "freed" sets exactly as the comment says; `direct` is the size of the first round.
- `graph` on an empty state returns the empty model.
Verify: `swift test --filter AcceptanceGraph`. Commit when green.

Part B, views (Sources/VisuaLLL), concrete:
1. Mode: add `case graph` (label "Graph") to Mode.swift; a fourth segment "Graph" in DetailHeader's Picker; a "Graph" item with ⌥⌘4 in the View menu; `case .graph: GraphView(entry: entry, onSelect: selectIssue)` in RootView.modeContent. Snapshot.swift needs no change (`--snapshot-mode graph` already parses through Mode(rawValue:)).
2. GraphView.swift: `let model = graph(entry.session.state)` once in body. Layout:
   - headline row above the graph (HStack, spacing 12): a 7 pt Palette.accent circle and "N ready" in .callout; then, when `bottleneckHeadline(model)` is non-nil, a "·" and that sentence in .callout semibold Palette.text; a Spacer; then a legend in .caption Palette.muted: "— blocks   ┄ parent   ● ready". Empty model: one muted line "No open work on this board." and nothing else.
   - the graph in `ScrollView([.horizontal, .vertical])` containing a `ZStack(alignment: .topLeading)` of fixed size: a Canvas (edges) under the node views. Geometry, all constants: slotWidth 180, slotHeight 56, columnGap 28, rowGap 72, padding 24. A node's slot origin is x = padding + order * (slotWidth + columnGap), y = padding + layer * (slotHeight + rowGap). Content width = padding * 2 + columns * slotWidth + (columns - 1) * columnGap where columns = the largest node count of any layer; height likewise with layerCount. Put this in one small `GraphGeometry` struct (slot(for: GraphNode) -> CGRect, plus `anchorTop`/`anchorBottom` centre points); it is geometry only.
   - open node (fills its slot): Palette.panel fill, corner radius 9, 1 pt Palette.line stroke; padding 10. Line 1 (HStack spacing 6): when `ready`, a 6 pt Palette.accent circle; the key in 11 pt monospaced Palette.muted; when not ready, `lock.fill` 9 pt orange with `.help("Blocked")`; Spacer; when `transitiveUnblocks > 0`, a capsule "frees N" (caption2 semibold, Palette.accent text on Palette.accent.opacity(0.16)) with `.help(freesSentence(key:count:))`. Line 2: the issue title (look it up in `entry.session.state.issues[node.id]`; title may be empty) in .caption Palette.text, one line, truncated tail. Tint by leverage: overlay the fill with Palette.accent.opacity(0.03 * Double(min(transitiveUnblocks, 5))). The bottleneck node (`model.bottleneck?.id == node.id`) gets a 2 pt Palette.accent stroke instead of the 1 pt line. Whole node is a Button(.plain) calling onSelect(key); `.help(title)`.
   - closed ghost: 140 x 32 centred in its slot, no fill, 1 pt Palette.line stroke, radius 8, the key in 11 pt monospaced plus the state word ("done"/"cancelled", from `state.issues[id]?.state.rawValue`) in caption2, all Palette.muted; the whole view `.opacity(0.55)`; also a Button that selects the key.
   - missing ghost: a 24 pt circle, 1 pt Palette.line stroke, "?" in caption2 Palette.muted, centred in its slot, `.help("Not on this board: \(node.id)")`, not clickable.
   - edges on the Canvas, drawn parent kind first then blocks so blocks sit on top. For each edge: from = bottom-centre of the from node's visible rect, to = top-centre of the to node's visible rect (for ghosts use the ghost rect, not the slot). Cubic curve: control1 = (from.x, from.y + dy/2), control2 = (to.x, to.y - dy/2) where dy = to.y - from.y. Same-layer edge (dy == 0, happens for parent edges): a U below both nodes: control points (from.x, from.y + 40) and (to.x, to.y + 40), ending at the bottom-centre of the target. Styles: blocks 1.5 pt Palette.muted.opacity(0.75), solid, with a 6 pt filled triangular arrowhead at the end pointing down (or towards the target for the U); parent 1 pt Color.white.opacity(0.22), dash [4, 4], same arrowhead smaller (4 pt); cycle edge (`edge.cycle`): 1.5 pt Color.red.opacity(0.7), dash [2, 3], arrowhead red.
   - idle cost: nothing animates, no timers; the Canvas redraws only when the state changes.
3. Check yourself (do NOT source agent-inkling.env for the app):
   swift build && .build/debug/VisuaLLL --snapshot "$PWD/.runs/try-graph.png" --snapshot-after 7 --snapshot-mode graph
   The VIS board has real edges: VIS-22 -> VIS-23, VIS-24; VIS-26 and VIS-25 -> VIS-27; ghosts VIS-14 -> VIS-26 and VIS-17 -> VIS-18. Expect the headline "Finishing VIS-22 frees 2 issues" and four ready dots.

Steps (each ends with a command you run and show): 1) NOTES.md plan, claim VIS-26. 2) Part A; `swift test --filter AcceptanceGraph`; commit. 3) Mode + picker + menu + an empty GraphView that shows the headline row; `swift build`; commit. 4) Geometry, nodes, edges; `swift build`; the snapshot above; commit. 5) `scripts/gate.sh 018` → GATE-018-PASSED; finish per PROTOCOL.md (you cannot see the picture: say so, and list what Dan should check: edges land on the nodes they join, the frontier dots, the bottleneck stroke, scrolling on a wide layer).

Not in this task: per-column graph toggle, frontier count in the sidebar or column headers, dragging nodes, zoom, grouping children under parents, light mode. Ideas under "Later" in NOTES.md.

A SwiftUI "unable to type-check this expression in reasonable time" error: split the body into smaller computed properties or subviews. Any compile error that survives two attempts: ask the director with the exact error.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted at f7ee9b8. First pass blocked only on a gate defect (it counted watch children of Dan's running app); orchestrator fixed the check; rerun passed. Snapshot: headline 'Finishing VIS-22 frees 2 issues', 3 ready, done issues as faded ghosts, locks on blocked nodes. Polish later: edge crossings.
