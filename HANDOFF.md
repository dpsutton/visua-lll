# Handoff

How to run the build, from this directory, each in its own terminal:

1. The board server (if not already running): `lll new "visua-lll" --key VIS --no-open`
2. The builder: `opencode2`, then paste the block from `agents/builder.md`.
3. The planner/reviewer: `claude --model claude-fable-5-2` (or the current Fable model), then paste the block from `agents/planner.md`.

They coordinate only through the VIS board (D18). Watch it in visua-lll itself (`dist/VisuaLLL.app`).

## State (2026-12-05, night)

- Accepted: tasks 001–027 except 009 (unused) and 016 (renumbered to 028). The app has: discovery and remote servers, sidebar, board, attention, activity, issue detail, search, onboarding, waiting-on-director, graph view (logjam/unlocks, ⌘G hold), rules (notifications, sound, bounce) and hooks.
- Open: VIS-18 (task 028, resource measurement): brief written; the planner should review it and add `brief-ready`.
- Ideas parked: ⌘G hold-to-peek awaits community feedback (VIS-29 comment).
- Leftovers to remove at some point: docker image `lll-remote-test:1.9.0`; scratch folder from the remote-access research.
