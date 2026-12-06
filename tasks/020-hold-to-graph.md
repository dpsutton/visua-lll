# 020: hold ⌘G to morph the board into the graph

Status: todo · lll issue VIS-29 · review notes at the bottom

## Goal
In Board mode, holding ⌘G animates the same cards from their columns into their left-to-right graph positions (task 019's layout), with edges fading in; releasing animates them back. It is a peek: the mode does not change. The point (Dan): "the current view rearranging to show a different relationship".

## Context the worker needs
- `Sources/VisuaLLL/BoardView.swift`, `IssueCard.swift`, `GraphView.swift` (task 019 layout), `VisuaLLLApp.swift` (modes, menu commands, snapshot flags). Pure model: `Sources/LLLCore/Graph.swift` (read only).
- docs/DESIGN.md.

## Priorities (in order)
1. Holding ⌘G morphs, releasing morphs back; each card visibly travels (same identity in both layouts), about 0.35 s, ease in-out. No mode change, no state lost (scroll position, selected issue).
2. Cards that are not in the graph (done and cancelled ones not referenced by an open issue) fade out while held; ghost nodes and edges fade in only in the held state.
3. Views only; nothing in LLLCore or LLLClient changes.

## Latitude
How the two layouts share one coordinate space (one ZStack with positions computed per layout is the simplest; `matchedGeometryEffect` across two hierarchies also works), edge fade timing, whether a small "Graph (hold ⌘G)" hint shows in the header.

## APIs to use
Key hold: `NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged])` installed in an `.onAppear` and removed in `.onDisappear` (AppKit is allowed in the app target); keyDown with characters "g" and `.command` in modifierFlags sets `held = true` (ignore `isARepeat` after the first); keyUp of "g", or a flagsChanged that drops `.command`, sets `held = false`; return nil from the monitor for the consumed ⌘G events so no beep. Animation: `withAnimation(.easeInOut(duration: 0.35))`, `.position(x:y:)` or `.offset`, `.opacity`, `.transition(.opacity)`, `matchedGeometryEffect(id:in:)` with `@Namespace` if you use two hierarchies.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "tests failed"; echo "$out" | grep -E "error|recorded an issue|✘" | head -20; exit 1; }
if echo "$out" | grep -Eq '✘|failed after'; then echo "some suite failed"; exit 1; fi
protected="Package.swift fixtures Tests Sources/LLLCore Sources/LLLClient Sources/VisuaProbe scripts tasks/PROTOCOL.md docs"
if ! git diff --quiet task-020-base HEAD -- $protected; then echo "this task changes Sources/VisuaLLL only"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|JSONDecoder|LLLJSON|Timer|DispatchQueue|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
grep -rq 'addLocalMonitorForEvents' Sources/VisuaLLL || { echo "expected an NSEvent local monitor for the ⌘G hold"; exit 1; }
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
before=$(pgrep -f 'lll --json-errors watch' | sort)
mkdir -p .runs
shot() { name=$1; shift; rm -f ".runs/020-$name.png"
  .build/debug/VisuaLLL --snapshot "$PWD/.runs/020-$name.png" --snapshot-after 7 "$@" & ap=$!
  ( sleep 25; kill $ap 2>/dev/null ) & killer=$!
  wait $ap || { echo "snapshot $name did not exit 0"; exit 1; }
  kill $killer 2>/dev/null || true
  test "$(stat -f %z ".runs/020-$name.png")" -gt 30000 || { echo "snapshot $name missing or too small"; exit 1; }; }
shot board
shot held --snapshot-hold-graph
[ "$(md5 -q .runs/020-board.png)" != "$(md5 -q .runs/020-held.png)" ] || { echo "held state renders the same as the board"; exit 1; }
sleep 1
after=$(pgrep -f 'lll --json-errors watch' | sort)
if [ -n "$(comm -13 <(echo "$before") <(echo "$after"))" ]; then echo "leftover lll watch children started by this gate"; exit 1; fi
echo GATE-020-PASSED
```
For Dan: in Board mode, hold ⌘G and release; the cards should travel, not cut.

## Worker prompt (paste into opencode2)

```text
You are implementing task 020 of visua-lll: holding ⌘G in Board mode morphs the board's cards into the left-to-right graph layout, and releasing morphs them back. Follow tasks/PROTOCOL.md. Your lll issue is VIS-29.

Read tasks/020-hold-to-graph.md (priorities, the named APIs, the Acceptance block), then Sources/VisuaLLL/BoardView.swift, IssueCard.swift, GraphView.swift, VisuaLLLApp.swift, and Sources/LLLCore/Graph.swift for the model (read only). Change only Sources/VisuaLLL.

Approach (the simplest that works): in Board mode, render the open cards in ONE ZStack keyed by issue id, each placed with `.position` at either its column position or its graph position depending on `held`; animate `held` with `withAnimation(.easeInOut(duration: 0.35))`. Compute both position maps from the same data you already use (columns(state) for the board, the graph model for the graph; reuse task 019's spacing). Cards absent from the graph fade out while held; graph edges and ghost nodes fade in only while held. If keeping the board's columns scrollable inside a ZStack gets awkward, it is fine for the held state to show the graph from its top-left and return to the previous scroll position on release.
Key handling: an NSEvent local monitor as named in the task file; consume ⌘G (return nil) so there is no beep; handle the case where ⌘ is released before G.
Snapshot: add `--snapshot-hold-graph`: in snapshot mode, start with held = true so the picture shows the held state.

Steps: 1) NOTES.md plan, claim VIS-29. 2) Positions + animation driven by a temporary toggle; snapshot both states; commit. 3) The key monitor; snapshot flag; commit. 4) `scripts/gate.sh 020` -> GATE-020-PASSED; finish per PROTOCOL.md, listing what you could not verify (the animation and the key feel need Dan).
Not in this task: a sticky toggle, other modes, crossing reduction.
```

## Review notes (director)
- (pending)
