# 021: graph direction setting, logjam by default; hide done issues

Status: accepted · lll issue VIS-30 · review notes at the bottom

## Goal
Dan's feedback on the graph: done issues fill the left column and the flow feels inverted. He wants "show the logjams" by default: the work that is blocking sits on the RIGHT, and everything waiting behind it piles up to its LEFT (backpressure). The opposite direction ("this unlocks these", blocked issues to the right) stays available as a setting. Done and cancelled issues are not drawn.

## Context the worker needs
- `Sources/VisuaLLL/GraphView.swift` and the ⌘G morph code (tasks 019, 020); `Sources/LLLCore/Graph.swift` (read only).

## Priorities (in order)
1. Direction is a single mirror of x: logjam mode places layer L at column (maxLayer - L), edges still run from blocker to blocked (so arrows point LEFT in logjam mode). Both Graph mode and the ⌘G morph honour it.
2. Done/cancelled ghost nodes and their edges are not drawn. Missing-id ghosts (issues not on this board) stay, they are real blockers.
3. Weight shows the jam: a card's border and "frees N" tag get stronger as its transitive unblock count rises (for example accent stroke opacity 0.3 + 0.7 × count / maxCount). Keep it subtle.
4. Views only; nothing in LLLCore, LLLClient or tests changes.

## Latitude
Exact weighting curve, the settings control's placement and wording.

## APIs to use
`@AppStorage("graphDirection") private var direction = "logjam"` (values "logjam" and "unlocks"; a per-viewer preference, so UserDefaults is right here). A small segmented `Picker` in the Graph header ("Logjam ◀" / "Unlocks ▶" or similar), plus a View menu item "Graph Direction" toggling it.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
protected="Package.swift fixtures Tests Sources/LLLCore Sources/LLLClient Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-021-base HEAD -- $protected; then echo "this task changes Sources/VisuaLLL only"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|JSONDecoder|LLLJSON|Timer|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
grep -rq 'graphDirection' Sources/VisuaLLL || { echo "missing the graphDirection setting"; exit 1; }
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
before=$(pgrep -f 'lll --json-errors watch' | sort)
mkdir -p .runs
shot() { name=$1; shift; rm -f ".runs/021-$name.png"
  .build/debug/VisuaLLL --snapshot "$PWD/.runs/021-$name.png" --snapshot-after 7 "$@" & ap=$!
  ( sleep 25; kill $ap 2>/dev/null ) & killer=$!
  wait $ap || { echo "snapshot $name did not exit 0"; exit 1; }
  kill $killer 2>/dev/null || true
  test "$(stat -f %z ".runs/021-$name.png")" -gt 30000 || { echo "snapshot $name missing or too small"; exit 1; }; }
shot logjam --snapshot-mode graph --snapshot-graph-direction logjam
shot unlocks --snapshot-mode graph --snapshot-graph-direction unlocks
[ "$(md5 -q .runs/021-logjam.png)" != "$(md5 -q .runs/021-unlocks.png)" ] || { echo "the two directions render the same"; exit 1; }
sleep 1
after=$(pgrep -f 'lll --json-errors watch' | sort)
if [ -n "$(comm -13 <(echo "$before") <(echo "$after"))" ]; then echo "leftover lll watch children started by this gate"; exit 1; fi
echo GATE-021-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 021 of visua-lll: a graph direction setting (logjam by default) and hiding done issues in the graph. Follow tasks/PROTOCOL.md. Your lll issue is VIS-30.

Read tasks/021-graph-direction.md (priorities, the named APIs, the Acceptance block), then Sources/VisuaLLL/GraphView.swift and the ⌘G morph code you or an earlier worker wrote (tasks 019 and 020), and Sources/LLLCore/Graph.swift for the model (read only). Change only Sources/VisuaLLL.

Do:
1. Add `@AppStorage("graphDirection")` with "logjam" (default) and "unlocks". In logjam mode the column of a node is (maxLayer - layer); edges keep blocker -> blocked, so their arrows point left; anchors swap sides (leave the blocker's LEFT edge, enter the blocked issue's RIGHT edge). Use the same placement function for Graph mode and the ⌘G morph, so both follow the setting.
2. Do not draw done/cancelled ghost nodes or their edges. Keep ghosts for missing ids. Recompute maxLayer over the nodes you draw.
3. Weight by transitive unblock count as described in the task file.
4. A segmented Picker in the Graph header and a View menu item to switch direction. Snapshot flag `--snapshot-graph-direction logjam|unlocks` sets it for the picture (without writing UserDefaults if you can avoid it; otherwise it is fine).
5. Check both directions with the two snapshot commands from the Acceptance block (do not source agent-inkling.env for the app). Commit. Then `scripts/gate.sh 021` -> GATE-021-PASSED and finish per PROTOCOL.md, listing what you could not verify.

Not in this task: crossing reduction, zoom, changes to the model.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted, first run. Dan then asked for arrows to always point right (toward the bottleneck in logjam mode): task 022.
