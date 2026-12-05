# Roadmap

One worker task at a time, in order. A brief (`tasks/NNN-*.md`) is written only after the task before it is reviewed, so each brief can use what the last one taught. Status lives on the lll board (team VIS) and in `tasks/NNN.status`.

## The loop

1. Director writes `tasks/NNN-name.md` and its lll issue, commits.
2. Director starts `scripts/run-task.sh NNN` in the background (worker = `opencode2 run`, then the gate, then `tasks/NNN.status`).
3. The worker asks questions as `@director` comments; `scripts/wake-director.sh` wakes the director, who answers with `@inkling`.
4. The script exits; that wakes the director, who reruns the gate, reads the diff and NOTES.md, and accepts (close issue, next task) or sends a correction (`scripts/run-task.sh NNN "…"`, same worker session).

Dan is needed only for the "look at it" checklists on view tasks and for anything the board marks as waiting for him.

## Milestones

**M0 Foundations**
- 001 package skeleton — done
- 002 fixtures and a recorded session from real lll — in progress

**M1 Core (`LLLCore`, pure, no processes)**
- 003 models and lenient decoding, tested against every fixture
- 004 `BoardState`, `reduce`, `plan`; the recorded session folds to snapshot-t1
- 005 attention rules and sidebar summary; `Invocation` builder; login-file parser

**M2 Client (`LLLClient`, tested with a fake `lll`)**
- 006 `LLLRunner`: one-shot commands, exit codes, diagnostics
- 007 `WatchProcess`: line stream, stderr status lines, termination
- 008 `BoardSession`: no-gap start, coalesced refetch, backoff, needs-login
- 009 `Discovery`: servers from config files, boards from `team list`

**M3 App (`VisuaLLL`)** — first point where the app shows this board
- 010 `AppModel` and the live sidebar (discovery, counts, live dot, ⌘1–9)
- 011 board view (columns, cards)
- 012 attention and activity views
- 013 issue detail (comments, docs as Markdown)
- 014 search (⌘K), keyboard navigation, Dock badge

**M4 Ship**
- 015 bundling script: `VisuaLLL.app` with Info.plist and icon
- 016 resource measurement with 10 boards; numbers recorded; README for Bryan
