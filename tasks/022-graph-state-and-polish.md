# 022: graph cards show work state; small polish fixes

Status: accepted · lll issue VIS-31 · review notes at the bottom

## Goal
In the graph, a jam behind work nobody is doing should look different from a jam behind work in progress. Plus two small known defects.

## Context the worker needs
- `Sources/VisuaLLL/GraphView.swift` (and the ⌘G morph's card rendering), `IssueCard.swift` (how board cards show claims and the waiting-on-director hand), `SidebarView.swift`.
- `needsDirectorLabel` in `Sources/LLLCore/Waiting.swift` (read only).

## Priorities (in order)
1. Graph cards: a small "claimed: NAME" capsule (same style as board cards) when `issue.claim != nil`, and the amber `hand.raised.fill` when the issue carries the needs-director label. An open, unclaimed, not-ready card stays plain.
2. Arrows always point to the right, in the direction work flows (Dan). In logjam mode that means each edge is drawn from the BLOCKED issue (left) to its blocker (right): "this is waiting to move through that". In unlocks mode edges already run blocker (left) to blocked (right). So the rule for both modes: the arrowhead sits at the right-hand end of the edge. Only drawing changes; the model's edge direction is untouched. Update the legend text to match (logjam: "→ waits on"; unlocks: "→ unlocks").
3. Fix: in the sidebar row, the counts line ("0 in progress · 1 in review") truncates when both the amber hand count and the mint badge show. Give the counts line priority (`.layoutPriority(1)`), let the badges keep a fixed size, and allow the counts line to wrap to two lines rather than truncate.
4. Views only.

## Latitude
Exact placement within the card's first or last line.

## APIs to use
Existing views; `.layoutPriority`, `.fixedSize`, `.lineLimit(2)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
protected="Package.swift fixtures Tests Sources/LLLCore Sources/LLLClient Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-022-base HEAD -- $protected; then echo "this task changes Sources/VisuaLLL only"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|JSONDecoder|LLLJSON|Timer|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
grep -q 'needsDirectorLabel' Sources/VisuaLLL/GraphView.swift || { echo "graph cards must show the needs-director hand"; exit 1; }
grep -q 'claim' Sources/VisuaLLL/GraphView.swift || { echo "graph cards must show claims"; exit 1; }
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
before=$(pgrep -f 'lll --json-errors watch' | sort)
mkdir -p .runs; rm -f .runs/022-graph.png
.build/debug/VisuaLLL --snapshot "$PWD/.runs/022-graph.png" --snapshot-after 7 --snapshot-mode graph & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap || { echo "snapshot run did not exit 0"; exit 1; }
kill $killer 2>/dev/null || true
test "$(stat -f %z .runs/022-graph.png)" -gt 30000 || { echo "snapshot missing or too small"; exit 1; }
sleep 1
after=$(pgrep -f 'lll --json-errors watch' | sort)
if [ -n "$(comm -13 <(echo "$before") <(echo "$after"))" ]; then echo "leftover lll watch children started by this gate"; exit 1; fi
echo GATE-022-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 022 of visua-lll: graph cards show who is working on them and whether they wait on the director; plus a sidebar truncation fix. Follow tasks/PROTOCOL.md. Your lll issue is VIS-31.

Read tasks/022-graph-state-and-polish.md, then Sources/VisuaLLL/GraphView.swift, IssueCard.swift (copy its claim capsule and hand marker styles), SidebarView.swift. Change only Sources/VisuaLLL.

Do the three priorities in the task file. Check with the snapshot command from the Acceptance block (do not source agent-inkling.env for the app); while you work, the issue you are claiming (VIS-31) is open and claimed, so it should show the claim capsule in the graph if it has edges, which it may not: that is fine. Commit. Then `scripts/gate.sh 022` -> GATE-022-PASSED and finish per PROTOCOL.md.

Small task. Not in this task: crossing reduction, new colours.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted, first run. Snapshot: logjam default, both blocked issues' arrows converge on VIS-22 (mint outline, frees 2), claim capsule on a graph card, legend '→ waits on'.
