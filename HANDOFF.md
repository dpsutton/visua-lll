# Handoff

Updated: 2026-12-05 night. **No coordinator any more (D18).** Start three things, each in its own terminal, from this directory:

1. The board server (if it is not already running): `lll new "visua-lll" --key VIS --no-open`
2. The builder: `opencode2`, then paste the block from `agents/builder.md`.
3. The planner/reviewer: `claude --model claude-fable-5-2` (or the current Fable model), then paste the block from `agents/planner.md`.

They coordinate only through the VIS board. Labels: `brief-ready` (builder may take it), `in-review` (planner reviews), `handed-back`, `planning`, `needs-plan`. Watch it in visua-lll itself (`dist/VisuaLLL.app`).

State at handover: VIS-18 (resource measurement) is being planned by a planner subagent of the old session; if it finished, its brief is tasks/028-resource-measurement.md and the planner panel should review it and add `brief-ready`. Nothing else is open except backlog.

---

## Day-one history (kept for reference)

Updated: 2026-12-05 evening (orchestrator: Opus).

## Running right now
- Board server (`lll new "visua-lll" --key VIS --no-open`), `scripts/wake-director.sh` (re-arm after each wake-up).
- Task 013 onboarding (`scripts/run-task.sh 013`), spec by the Fable planner. Before accepting, its gate log must show REMOTE-CHECK-PASSED (docker rig), not SKIPPED.

## Runway (queued, prepared, not yet committed)
- `.queue/014/` search, keyboard, board order; `.queue/015/` icon candidates + app bundle. Each holds the brief, stubs and acceptance tests to copy over the repo.
- `.queue/_held/scripts/run-queue.sh`: after 013 is accepted, move it to `scripts/`, commit, then run `scripts/run-queue.sh 014 015` in the background. It applies each staged task, commits, tags `task-NNN-base`, runs the worker and gate, and stops at the first non-PASSED. Review each passed task afterwards (gate rerun, snapshot, diff) and close its issues.
- 016 resource measurement is not staged: it needs ~10 live boards; plan it with the planner (isolated config homes, several `lll new` servers or the docker rig).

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
