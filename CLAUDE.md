# visua-lll

A native macOS app (SwiftUI, SwiftPM) that shows lll boards. lll is a shared board for people and coding agents (tasks, claims, findings, decisions) by Dan's coworker Bryan; its web board is hard to find with Cmd-Tab, so this is a light native window with a workbench-style sidebar of many boards. Plan: `docs/PLAN.md`; architecture: `docs/ARCHITECTURE.md`; decisions: `docs/DECISIONS.md`; look: `docs/DESIGN.md`.

## Non-negotiables

- **The CLI is the product; the app is a thin client.** Every value shown comes from lll's CLI contract (`reference/lll-cli-contract.md`, lll 1.9.0). The app runs `lll … --json` and `lll watch --json --activity`; it never talks to a server directly. Exceptions are listed in DECISIONS.md (D1, D3).
- **Presentation only.** visua-lll shows how work is coordinated; it does not coordinate, schedule or assign work, and it never writes to lll.
- **Snapshot plus deltas,** one `lll watch` child per board, resumable with `--after CURSOR`.
- **A regular Dock app,** bundled by `scripts/bundle.sh`. **Light:** no WebKit, event-driven, idle CPU near zero.
- **Pure core, thin shell:** `LLLCore` is pure and unit-tested; `LLLClient` runs processes and reads files; `VisuaLLL` only renders and performs UI actions.

## How work happens

Independent agents work through this project's own lll board (team VIS). There is no coordinator: lll is a semaphore with an activity log, and each agent chooses its own work and records it there (D18). Standing prompts: `agents/builder.md` (opencode2 + Inkling) and `agents/planner.md` (Claude on Fable). Starting them: `HANDOFF.md`.

If you are one of those agents, your prompt says what to do. If you are a plain Claude session asked to help, read the board first (`lll issue list --team VIS`) and do not take claimed work.

## Conventions

- **Briefs:** `tasks/NNN-name.md` (structure in `tasks/TEMPLATE.md`; the newest briefs show the style: rules plus an example table the builder turns into tests). An issue's description names its brief as `Brief: tasks/NNN-name.md`. Briefs before 025 mention a "director": that was the day-one loop; read it as "the planner".
- **Gates:** each brief ends with a mechanical Acceptance block; `scripts/gate.sh NNN` runs it and must print `GATE-NNN-PASSED`. Older gates diff protected paths against a local git tag `task-NNN-base`; new briefs should not: rely on the tests themselves and on review of the diff, and if a base is needed, the builder records `Base: <sha>` as a comment on the issue when it starts (the issue's log is where that fact belongs). Use `if …; then exit 1; fi`, never a bare `! grep`.
- **Worker rules:** `WORKER-RULES.md` and `tasks/PROTOCOL.md`.
- **Board labels:** `brief-ready`, `handed-back`, `planning`, `needs-plan`, `needs-director` (an agent is waiting on an answer), `later`.
- **Identities:** `agent-inkling.env` (builder), `agent-planner.env` (planner); both gitignored. Plain `lll` with no env file is Dan.
- **UI review without a screen:** the app photographs itself: `.build/debug/VisuaLLL --snapshot PATH [--snapshot-after S] [--snapshot-mode board|attention|activity|graph] [--snapshot-issue KEY] [--snapshot-search TEXT] [--snapshot-graph-direction logjam|unlocks]`.
- **Test helpers:** `fixtures/` (real lll output), `fixtures/bin/fake-lll`, `scripts/remote-rig.sh` (throwaway lll server in docker), `scripts/capture-fixtures.sh`.
