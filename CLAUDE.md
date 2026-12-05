# visua-lll: director brief (for Fable / Claude)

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
