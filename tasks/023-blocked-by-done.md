# 023: "blocked by" must not list finished blockers

Status: accepted · lll issue VIS-33 · review notes at the bottom

## Goal
Dan sees issues described as blocked by issues that are already done. Cause: the issue detail panel's "blocked by" line lists every id in `blocked_by` (lll keeps the edge after the blocker closes), via `IssueDetail.blockedKeys`. The card lock and the graph already use `isBlocked` and are right.

## Context the worker needs
- `Sources/VisuaLLL/IssueDetailPanel.swift` (the "blocked by" meta row, line ~191) and `Sources/LLLCore/IssueDetail.swift` (`blockedKeys`, `blockedByRefs` which carry each blocker's `state`).

## Priorities (in order)
1. The "blocked by" row lists only blockers whose state is open (`IssueState.isOpen`), plus any id in `issue.blockedBy` that has no ref (not visible; it still blocks, as `isBlocked` treats it): show those as "1 not visible".
2. Finished blockers are shown separately and quietly: a muted row "was blocked by" with their keys, or omitted if you think it clutters; your call.
3. Small change; add a pure helper in LLLCore with a test if it makes the view simpler (for example `openBlockerKeys`), otherwise keep it in the view.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift Sources/LLLClient Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-023-base HEAD -- $protected; then echo "protected files changed"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|JSONDecoder|LLLJSON|Timer|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
mkdir -p .runs; rm -f .runs/023-detail.png
.build/debug/VisuaLLL --snapshot "$PWD/.runs/023-detail.png" --snapshot-after 7 --snapshot-issue VIS-18 & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap || { echo "snapshot run did not exit 0"; exit 1; }
kill $killer 2>/dev/null || true
test "$(stat -f %z .runs/023-detail.png)" -gt 30000
echo GATE-023-PASSED
```
For review: `.runs/023-detail.png` shows VIS-18, whose only blocker VIS-17 is done: no "blocked by VIS-17".

## Worker prompt (paste into opencode2)

```text
You are implementing task 023 of visua-lll: the issue detail panel lists finished blockers under "blocked by". Follow tasks/PROTOCOL.md. Your lll issue is VIS-33.

Read tasks/023-blocked-by-done.md, Sources/VisuaLLL/IssueDetailPanel.swift and Sources/LLLCore/IssueDetail.swift. Fix as the task file says. Verify with real data: `lll issue view VIS-18 --team VIS --json | jq .blocked_by_refs` (VIS-17 is done), then the snapshot from the Acceptance block (do not source agent-inkling.env for the app). Commit. `scripts/gate.sh 023` -> GATE-023-PASSED; finish per PROTOCOL.md.
Small task.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted, first run. VIS-18 detail shows 'was blocked by VIS-17' in muted text; no blocked-by line. Note: Dan's other report (VIS-26 arrow to VIS-27) was a stale app build, not a bug.
