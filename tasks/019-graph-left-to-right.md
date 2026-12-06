# 019: graph view left to right

Status: accepted · lll issue VIS-28 · review notes at the bottom

## Goal
The graph reads left to right: each layer is a column, and within a column issues stack top to bottom in the same order as the flat board list (priority, then number). So the familiar vertical list "splays out" sideways along dependencies: what must happen first is on the left, what it unblocks is to the right.

## Context the worker needs
- The graph view from task 018 (`Sources/VisuaLLL/`, the Graph mode) and the pure model in `Sources/LLLCore/Graph.swift` (layer = longest path, order within layer already priority then number).
- Dan's words: "imagine the flat list, which is vertical, splays left and right to show the temporal relationship between issues that are currently in a vertical list".

## Priorities (in order)
1. Layers become columns (x = layer, y = order within layer); edges run left to right (leave a node's right edge, enter the next node's left edge). Nothing in LLLCore changes.
2. Still readable: the headline, legend, ready dots, frees counts, locks and ghosts all stay; the canvas scrolls both ways for large boards.
3. Small: this is a change to positions and edge anchors, not a rewrite.

## Latitude
Column width and spacing (about 240 wide nodes, 80 between columns, 14 between rows is a fine start), curve shape.

## APIs to use
The existing Canvas/view code; `ScrollView([.horizontal, .vertical])`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
protected="Package.swift fixtures Tests Sources/LLLCore Sources/LLLClient Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-019-base HEAD -- $protected; then echo "this task changes Sources/VisuaLLL only"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|JSONDecoder|LLLJSON|Timer|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
before=$(pgrep -f 'lll --json-errors watch' | sort)
mkdir -p .runs; rm -f .runs/019-graph.png
.build/debug/VisuaLLL --snapshot "$PWD/.runs/019-graph.png" --snapshot-after 7 --snapshot-mode graph & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap || { echo "snapshot run did not exit 0"; exit 1; }
kill $killer 2>/dev/null || true
test "$(stat -f %z .runs/019-graph.png)" -gt 30000 || { echo "snapshot missing or too small"; exit 1; }
[ "$(md5 -q .runs/019-graph.png)" != "$(md5 -q .runs/018-graph.png 2>/dev/null)" ] || { echo "graph looks unchanged"; exit 1; }
sleep 1
after=$(pgrep -f 'lll --json-errors watch' | sort)
if [ -n "$(comm -13 <(echo "$before") <(echo "$after"))" ]; then echo "leftover lll watch children started by this gate"; exit 1; fi
echo GATE-019-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 019 of visua-lll: turn the graph view so it reads left to right. Follow tasks/PROTOCOL.md. Your lll issue is VIS-28.

Read tasks/019-graph-left-to-right.md, then the Graph mode view code in Sources/VisuaLLL/ (from task 018) and, for reference only, Sources/LLLCore/Graph.swift. Change only Sources/VisuaLLL (the gate enforces it).

Do: position each node at x = layer, y = order within the layer (columns left to right, rows top to bottom in the model's existing order); anchor edges at the right edge of the source and the left edge of the target, curving horizontally; keep headline, legend, dots, frees counts, locks and ghosts; make the canvas scroll both ways. Check with the snapshot command from the Acceptance block (do not source agent-inkling.env for the app). Commit. Then `scripts/gate.sh 019` -> GATE-019-PASSED and finish per PROTOCOL.md, listing what you could not verify (how it looks).

Small task: positions and edge anchors only. Not in this task: crossing reduction, zoom, minimap.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted, first run. Snapshot: two columns left to right, blockers on the left, edges into the left edge of what they block, done ghosts kept.
