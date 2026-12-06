# 024: fewer edge crossings in the graph

Status: accepted · lll issue VIS-32 · review notes at the bottom

## Goal
Order nodes within each layer so edges cross less, while keeping today's order as the tie-break. A pure change to `graph(_:)` in `Sources/LLLCore/Graph.swift`; the views pick it up unchanged.

## This task tries a new way of specifying (Dan's suggestion)
No director-written test file. The brief gives the rule and a table of examples; YOU write the tests, one per row, named after the row, in `Tests/LLLCoreTests/GraphCrossingTests.swift`. The orchestrator checks that every row is encoded faithfully. If a row contradicts the rule, ask `@director`; do not adjust the row.

## Rule
1. Compute layers as today (unchanged).
2. Initial order within each layer: today's sort key.
3. Then 4 sweeps of the barycenter heuristic: sweep layer 1 → max using each node's mean `order` of its neighbours in the previous layer (blocks edges only), then max-1 → 0 using neighbours in the next layer, twice. A node with no neighbours in the reference layer keeps its current position value. Sort by (barycenter, previous order) so ties keep the existing order; renumber `order` 0…n-1 after each layer.
4. Never change `layer`, `ready`, counts, or edges. Parent edges are ignored for ordering, as for layering.
5. Deterministic: same input, same output.

## Examples (each is one test; issues are open unless noted; "X←Y" means X blocked by Y)
| # | Board | Expected |
|---|---|---|
| 1 | A, B in layer 0 (A before B by priority); C←B, D←A in layer 1 (C before D by priority) | layer 1 order becomes D, C (follows its blockers), layer 0 stays A, B: zero crossings |
| 2 | A←X, B←Y with X, Y in layer 0 in order X, Y and A, B already in order A, B | unchanged (already zero crossings) |
| 3 | Any board with no edges | every order identical to today's |
| 4 | The FIX-12 demo shape: R(done)→A; B,C,D←A; E←B,C; F←C,D; G←E,F; H←G | crossings counted over blocks edges between adjacent layers is 0 |
| 5 | Two-cycle A←B, B←A | does not crash; layers and cycle flags as today |
| 6 | Existing AcceptanceGraph tests | still pass unchanged (if one asserts an `order` that the sweep changes, ask @director; do not edit it) |
Write a small private helper in the test file that counts crossings between adjacent layers from a `GraphModel`, for example 4.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
test -f Tests/LLLCoreTests/GraphCrossingTests.swift || { echo "missing GraphCrossingTests.swift"; exit 1; }
[ "$(grep -c '@Test' Tests/LLLCoreTests/GraphCrossingTests.swift)" -ge 5 ] || { echo "expected one test per example row (at least 5)"; exit 1; }
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests Tests/LLLCoreTests/TestSupport.swift Sources/LLLClient Sources/VisuaLLL Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-024-base HEAD -- $protected; then echo "this task changes Sources/LLLCore/Graph.swift and its new test file only"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit)|Process\(|FileManager' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
echo GATE-024-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 024 of visua-lll: fewer edge crossings in the graph. Follow tasks/PROTOCOL.md. Your lll issue is VIS-32.

Read tasks/024-fewer-crossings.md (the rule, the example table, the Acceptance block) and Sources/LLLCore/Graph.swift, plus Tests/LLLCoreTests/AcceptanceGraphTests.swift for how boards are built in tests. This task has no director-written test: write Tests/LLLCoreTests/GraphCrossingTests.swift yourself, one @Test per example row, named after it (for example `row1_followsBlockers`). Then implement the rule in graph(_:). Change only Graph.swift and the new test file.

Steps: 1) NOTES.md plan, claim VIS-32. 2) The test file with all rows (they will fail at first); commit. 3) The barycenter sweeps; `swift test`; commit when green. 4) `scripts/gate.sh 024` -> GATE-024-PASSED; finish per PROTOCOL.md.
If a row seems to contradict the rule, or an existing acceptance test pins an order the sweep changes, ask @director with the row and what you computed.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted, first run plus one question. First task specified as an example table: the worker wrote six tests, one per row, faithfully. Its question was right: the sweeps change orders the task-018 acceptance test pinned; orchestrator updated those expectations to the worker's computed values.
