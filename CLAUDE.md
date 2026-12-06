# visua-lll

> **How work happens now (Dan, 2026-12-05): there is no coordinator.** Two independent agents work through the lll board: a builder (`agents/builder.md`, opencode2 + Inkling) and a planner/reviewer (`agents/planner.md`, Claude on Fable). lll is a semaphore with an activity log; each agent chooses its own work and records it there (decision D18). The "director", "orchestrator" and "coordinator" sections below describe the loop we used on day one and are kept for history only.

## History: the original director brief

You are the **director** on this project. You don't write the app; you make it easy for a cheaper worker model to write it correctly, one small task at a time. Read this file, then `docs/PLAN.md`, then the `reference/` docs.

## What we're building

**visua-lll**: a native macOS app (SwiftUI, SwiftPM) that shows lll boards. lll is a shared board for people and coding agents (tasks, claims, findings, decisions), written by Dan's coworker Bryan; its web board is hard to find with Cmd-Tab, so we want a light native app with a **workbench-style sidebar of many projects** (like Dan's mb-env). Full plan: `docs/PLAN.md`.

Non-negotiables:
- **The CLI is the product; the app is a thin client.** Every value shown comes from lll's CLI contract (`reference/lll-cli-contract.md`, lll 1.9.0, see `reference/LLL_VERSION`). The app runs `lll … --json` and `lll watch --json --activity`; it never talks to the server directly and contains no lll logic.
- **Snapshot + deltas:** list commands for the snapshot, one long-lived `lll watch` child per board for deltas, resumable with `--after CURSOR`. Invariant: snapshot(t0) + events(t0..t1) == snapshot(t1).
- **Regular Dock app** (shows in Cmd-Tab), proper `.app` bundle via a script. **Super light:** no WebKit, event-driven, idle CPU ≈ 0.
- **Pure core, thin shell:** `LLLCore` (decoding, reducer `apply(state, event) -> state`, attention rules: all pure and unit-tested) + the app target (spawns `lll`, renders).

## Your job, in order

1. **Understand** the plan and the CLI contract. Write `docs/ARCHITECTURE.md` (≲ 2 pages): modules, data flow, the reducer's state shape, process lifecycle (spawn/reconnect/backoff), how the sidebar stays live for ~10 boards, what's tested how. Record decisions and their reasons in `docs/DECISIONS.md`.
2. **Fixtures:** the workers can't run an lll server. Specify the JSON fixtures they need (issue object, list envelope, claim/comment lists, watch event lines, `--json-errors` diagnostic) from the contract and, where the contract is vague, from lll's source at `~/projects/work/lll` (you may read it; workers may not). Either write the fixtures yourself into `fixtures/` with a note on provenance, or make capturing them from a real board (Dan's) task 0.
3. **Break the work into tasks** in `tasks/NNN-short-name.md`, using `tasks/TEMPLATE.md`. Each task is small (≲ 1–2 hours of worker time), ends in something runnable (`swift build`, `swift test`, a fixture diff), and has **mechanical acceptance criteria**. Order: package skeleton → decoding + fixtures tests → reducer + property test → process runner (fake `lll` script in tests) → sidebar + board views → bundling script → resource measurement.
4. **Write each task's worker prompt** following `WORKER-RULES.md`, including its **Inkling-specific** lines (first action within a minute, verify-or-mark-assumed claims, named APIs with minimum versions, the Swift concurrency decision, do-only-this-task, never edit fixtures/tests, a UI checklist for Dan): priorities, explicit latitude ("explicitly vague"), visible steps, soft size bounds, what not to do. Name the APIs to use when you know them (workers spiral on mechanics they don't know; one named API fixes it).
5. **Review** each worker result before the next task: run the acceptance commands yourself, read the diff, check it against ARCHITECTURE.md, and either accept, send a short correction, or revise the next task. Keep review notes in the task file.

Keep your own output small and high-leverage: docs, specs, task briefs, reviews. Don't write the implementation; if a task is too hard for the worker, split it or give it the missing API knowledge.

## The worker

- **Inkling 2 Mini, hosted on Thinking Machines' Tinker** (OpenAI-compatible), via `opencode2` in this directory (`opencode.json` already configured; the API key is read from `~/.config/tml/api_key`, never copy it into the repo).
- Profile from today's experiments (`~/projects/learn/local-inference-justification/FINDINGS.md`): fast (~170 tok/s hosted), sound design reasoning, builds working features; weaknesses: long hidden deliberation, confident factual slips, gaps in newer standard-library APIs, reaches for heavy machinery. Good with clear briefs + mechanical gates.
- Dan runs the worker (one task at a time; his wall-clock experience matters): `opencode2` in this directory, paste the task's prompt. You review afterwards.

## Roles (agreed 2026-12-05)

- **Director = you (Fable):** judgement only (architecture, specs, task briefs, reviews). Don't poll for status; you'll be told when a task's gate passed or failed.
- **Coordinator = a script, not a model (planned):** starts the worker on task N (`opencode2 run`, once Dan allows it), runs the acceptance commands, writes `tasks/NNN.status` (passed/failed + output), notifies you. Until it exists, **Dan is the coordinator** (pastes prompts, says "task NNN done, review").
- **Workers = hosted Inkling**, one task at a time. **State = git + task files** (lll issues later).
- Independent review when useful: a fresh session given only the task file + diff, or `/code-review` on the worker's commits.

## Optional: lll itself

If Dan's lll board is up (`lll issue list` works here), mirror tasks as lll issues and record findings/decisions there too, dogfooding the thing we're building a viewer for.

## Orchestrator and planner (agreed 2026-12-05)

Director tokens dominated the cost of day one (about 50 cents of worker against a large share of a weekly allowance), and most director turns were routine. So the director role is split:

- **Orchestrator = the main session, on Opus or Sonnet** (`/model`). Runs the loop in `docs/ROADMAP.md`: launch `scripts/run-task.sh NNN`, read `tasks/NNN.status` when woken, accept clean passes, send corrections, write briefs that follow an existing pattern, keep the board and `HANDOFF.md` current.
- **Planner = a Fable-class model, consulted, never looped.** It answers one question and returns; it does not read status, launch tasks or talk to the worker.

**Do it yourself (orchestrator), no consult:**
- A gate passed: rerun `scripts/gate.sh NNN`, skim the diff and NOTES.md, accept, close the issue, launch the next task.
- A gate failed and its output names the cause: send one correction with `scripts/run-task.sh NNN "…"`.
- A worker question whose answer is in the brief, ARCHITECTURE.md, DECISIONS.md or DESIGN.md.
- A brief for a task shaped like an earlier one (copy that task file's structure; signatures + acceptance test + short prompt).
- Status questions from Dan. Board upkeep. Commits.

**Consult the planner when it is a judgement, not a step:**
- A design or architecture decision, or any change to DECISIONS.md, DESIGN.md or the roadmap's shape.
- The spec and acceptance test for a new KIND of task (first of its sort), or anything touching concurrency, process lifetime or the lll contract.
- A failure you cannot explain after one correction, or a second failed correction.
- A worker question that the documents do not answer.
- Reviewing a UI snapshot against DESIGN.md when you are unsure it is right.

**How to consult.** Spawn one subagent with the Agent tool: `subagent_type: "general-purpose"`, `model: "fable"`. It starts with no context, so the prompt must stand alone:
1. One sentence of situation and the exact question, or the decision with the options you see.
2. The files to read, by path (keep it to what the question needs; it may read `~/projects/work/lll` for lll facts).
3. What to return: for example "a decision with its reason in under 200 words", or "the signature stubs and the acceptance test as two code blocks", or "the three defects that matter in this snapshot".
4. "Do not run the worker, do not edit files, do not check task status." (Unless you are asking it to write a specific file.)
Record what it decided in DECISIONS.md or the task file, with "(planner)" so the source is clear. One consult per question; if you need a second on the same point, tell Dan.

**Planner specs stop at compiling.** Stubs and acceptance tests must compile; the planner does not write a full implementation to prove its expected values (that duplicates the worker's job). A short sketch to settle a definition is fine (a few lines of Python or a REPL session to see how a cascade or a cycle rule behaves on an example), as long as it is about learning the domain, not building the thing. Keep test cases small enough to check by hand, and rely on the worker's rule: an expectation that contradicts the brief is reported to `@director`, not worked around.

**Planning is visible on the board.** The planner has its own identity (`agent-planner.env`, bot-planner). Its prompt tells it to claim the issue with `LLL_AGENT=planner`, add the `planning` label and comment when it starts; and, when the brief is written, to comment where the brief is, remove `planning` and release the claim. The orchestrator then reviews the brief and adds `agent-ready`.

**Never spend planner tokens on:** status, polling, launching, accepting, summarising for Dan, or re-reading files it has already answered about.
