# Roadmap

Work items live on the VIS lll board; this file is the outline. Agents take work from the board as described in HANDOFF.md (no coordinator, D18).

## Milestones

**M0 Foundations**
- 001 package skeleton — done
- 002 fixtures and a recorded session from real lll — done

**M1 Core (`LLLCore`, pure, no processes)**
- 003 (done) models and lenient decoding, tested against every fixture
- 004 (done) `BoardState`, `reduce`, `plan`; the recorded session folds to snapshot-t1
- 005 (done) attention rules and sidebar summary; `Invocation` builder; login-file parser

**M2 Client (`LLLClient`, tested with a fake `lll`)**
- 006 (done) `LLLRunner` and `WatchProcess` (one-shot commands; long-lived watch child)
- 007 (done) `BoardSession`: no-gap start, coalesced refetch, backoff, needs-login
- 008 (done) `Discovery` and `visua-probe`, proven against the real CLI

**M3 App (`VisuaLLL`)**
- 010 (done) `Workbench` model, live sidebar, board columns, Dock badge, self-snapshot mode — first point where the app shows this board
- 011 (done) visual pass: dark, mb-env Workbench style (`docs/DESIGN.md`)
- 012 (done) attention and activity views, issue detail (comments, docs as Markdown)
- 013 search (⌘K), keyboard navigation, hide and reorder boards

**M3b Onboarding** (VIS-21)
- first-run welcome, add a board from a folder, add a remote server with a pasted token (decision D12)

**M4 Ship**
- 014 bundling script: `VisuaLLL.app` with Info.plist and icon
- 015 resource measurement with 10 boards; numbers recorded; README for Bryan

**M5 Rules and hooks** (later; VIS-22..24)
- derived events in the core (waiting appeared, bot claim ended, stuck N hours, board offline)
- built-in rules with switches (notification, sound, Dock bounce)
- hooks: executables in `~/.config/visua-lll/hooks/` fed events as JSON; no embedded scripting runtime
