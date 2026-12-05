# Handoff (state of the build; the orchestrator keeps this current)

Updated: 2026-12-05 evening.

## Running right now
- Board server: `lll new "visua-lll" --key VIS --no-open` (API 127.0.0.1:8090, web :8100). It is a background command of the director session; if that session ended, start it again in a terminal.
- `scripts/wake-director.sh`: must be re-armed in the background after every wake-up (pass the last cursor it printed).
- Task 012, second pass (`scripts/run-task.sh 012 "…correction…"`): first pass ended before the issue detail panel was finished; gate said "snapshots are identical".

## Done and accepted
001 skeleton · 002 fixtures · 003 models/decoding · 004 state/reduce/plan · 005 derived/invocation/config · 006 runner/watch process · 007 board session · 008 discovery + visua-probe (proven against real lll) · 010 workbench, sidebar, board · 011 dark visual pass.

## Next, in order
1. Accept 012 (view the four `.runs/012-*.png`; the bright sidebar rule and short footer rule from 011 should be fixed). If the second pass fails, split the detail panel into its own task.
2. After 012 passes: commit the doc changes held back by its gate: add milestone M5 to `docs/ROADMAP.md`; add decision D12 (remote servers: one `LLL_CONFIG_HOME` per server under `~/.config/visua-lll/servers/<id>/`, CLI stores the token; findings are in the comment on VIS-21).
3. VIS-21 onboarding (first run, add board from folder, add remote server with a pasted token, plain-language states, app state in `~/.config/visua-lll/`). New kind of task: consult the planner for the spec. Test rig: docker image `lll-remote-test:1.9.0` (recipe in the VIS-21 comment).
4. VIS-14 search, keyboard navigation, hide and reorder boards.
5. VIS-20 icon (Dan picks from candidates), then VIS-17 bundling, VIS-18 resource measurement.
6. M5 rules and hooks: VIS-22, VIS-23, VIS-24.

## Conventions that are easy to miss
- Every task: director-written signature stubs with `fatalError("task NNN")`, a director-owned `Acceptance*Tests.swift` compiled BEFORE hand-off, then `git tag task-NNN-base`; the gate diffs protected paths against that tag. Do not commit to a protected path while that task runs.
- Gates use `if …; then exit 1; fi`, never a bare `! grep`.
- UI tasks: the app photographs itself (`VisuaLLL --snapshot PATH [--snapshot-mode …] [--snapshot-issue KEY]`); the screen cannot be captured from the session.
- Board identities: `. ./agent-fable.env` for the director, `agent-inkling.env` for the worker; plain `lll` (no env) is Dan, needed for team management.
- Worker facts: `tasks/*.md` review notes; worker rules: `WORKER-RULES.md`, `tasks/PROTOCOL.md`.
- Leftovers to remove when onboarding is done: docker image `lll-remote-test:1.9.0`; scratch folder `…/scratchpad/remote` (holds dead test credentials).
