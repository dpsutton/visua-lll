# 017: "waiting on director" state in the app

Status: accepted · lll issue VIS-25 · review notes at the bottom

## Goal
Issues where an agent is blocked on its director (label `needs-director`, see tasks/PROTOCOL.md) are visible at a glance: a count in the sidebar row, a section at the top of the Attention view, and a marker on their cards.

## Context the worker needs
- Stub: `Sources/LLLCore/Waiting.swift`. Test: `Tests/LLLCoreTests/AcceptanceWaitingTests.swift`.
- `docs/DESIGN.md`; views in `Sources/VisuaLLL/` (SidebarView, AttentionView, IssueCard, Snapshot).

## Priorities (in order)
1. Acceptance test passes; views stay views.
2. The state is unmistakable but calm: amber (`.orange`), not red; distinct from "waiting for me" (mint).
3. Small: this is a few dozen lines.

## Latitude
Exact wording, symbol (suggest `hand.raised.fill`), placement within the row and card.

## APIs to use
Existing views; `Image(systemName:)`; `.help(_:)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
echo "$out" | grep -Eq 'Suite "?AcceptanceWaiting"? passed' || { echo "AcceptanceWaiting did not pass"; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md docs Sources/VisuaProbe"
if ! git diff --quiet task-017-base HEAD -- $protected; then echo "protected files changed since task-017-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources; then echo "stubs remain"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|contentsOfFile|JSONDecoder|LLLJSON|Timer|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
grep -rq 'waitingOnDirector' Sources/VisuaLLL || { echo "the views must use waitingOnDirector"; exit 1; }
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
( . ./agent-fable.env; lll issue update VIS-25 --team VIS --add-label needs-director >/dev/null )
mkdir -p .runs; rm -f .runs/017-attention.png
.build/debug/VisuaLLL --snapshot "$PWD/.runs/017-attention.png" --snapshot-after 7 --snapshot-mode attention & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap; rc=$?
kill $killer 2>/dev/null || true
( . ./agent-fable.env; lll issue update VIS-25 --team VIS --remove-label needs-director >/dev/null )
[ $rc -eq 0 ] || { echo "snapshot run did not exit 0"; exit 1; }
test "$(stat -f %z .runs/017-attention.png)" -gt 30000 || { echo "snapshot missing or too small"; exit 1; }
echo GATE-017-PASSED
```
For review: `.runs/017-attention.png` (VIS-25 is labelled during the snapshot, so it appears in the new section).

## Worker prompt (paste into opencode2)

```text
You are implementing task 017 of visua-lll: show issues that are waiting on their director. Follow tasks/PROTOCOL.md. Your lll issue is VIS-25.

Read: tasks/017-waiting-on-director.md, Sources/LLLCore/Waiting.swift (stub), Tests/LLLCoreTests/AcceptanceWaitingTests.swift, docs/DESIGN.md, and Sources/VisuaLLL/SidebarView.swift, AttentionView.swift, IssueCard.swift. Do not edit acceptance tests, docs, scripts, or the stub's signatures.

Shell note: single-quote `lll issue comment` text; no backticks inside it.

Do:
1. Implement waitingOnDirector (the test pins the exact behaviour). `swift test`. Commit.
2. Sidebar row: when `waitingOnDirector(state).count > 0`, add an amber (`.orange`) `hand.raised.fill` symbol with the count next to the existing waiting-for-me badge (the mint badge stays for waiting-for-me). `.help("N waiting on director")`.
3. AttentionView: a new first section "WAITING ON DIRECTOR" listing those issues (same row or card style as the other sections); hidden when empty.
4. IssueCard: when the card's issue has the label (use `needsDirectorLabel`, case-insensitive), show the small amber hand symbol on its first line, and do NOT also show the label as a grey capsule.
5. `scripts/gate.sh 017` → GATE-017-PASSED (it labels VIS-25 for a moment so the snapshot has something to show; that is expected). Finish per PROTOCOL.md.

Small task: a few dozen lines. Not in this task: a separate sidebar section, notifications, setting the label from the app (the app is read-only).
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted, first run. Snapshot: amber hand count in the VIS sidebar row, WAITING ON DIRECTOR section first in Attention, hand marker on the card. Polish later: the sidebar counts line truncates when both badges show.
