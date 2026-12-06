# Worker protocol (every task)

Every worker prompt says "follow tasks/PROTOCOL.md". The task file wins where the two differ.

## Start
1. Within a minute: add a "Task NNN" section to NOTES.md (up to about 15 lines: plan, what you are unsure of). Then make the first file or run the first command. If you have been reasoning for a while without a tool call, stop, write your thinking into NOTES.md, and run something.
2. Board identity: begin every shell command that uses `lll` with `. ./agent-inkling.env; export LLL_AUTO_UPDATE=0;`. Never print, copy or commit that file or its values.
3. Your issue is already claimed and started for you by `scripts/worker.sh` (it took it from the board with `lll issue next --claim`). Do not claim, start, release or change its state yourself.

## While working
- Do only this task. Ideas and follow-ups go in NOTES.md under "Later".
- Small steps; each ends in a command you run and show. Commit after each green step, staging only files you created or changed, by path (never `git add -A` or `git add .`).
- Let the compiler and tests decide details. Prefer the simplest standard-library approach. No third-party packages. No WebKit.
- Do not change `Package.swift` settings (tools version, language mode, platform) unless the task says so. If the toolchain seems broken, stop and write a minimal reproduction in NOTES.md.
- A compiler or concurrency error that survives two attempts: stop and ask (below) with the exact error.
- Any claim about data, fixtures or the environment is checked with a command or a file read; in NOTES.md mark each "verified (how)" or "assumed".
- Never edit `fixtures/`, existing tests, `docs/`, `reference/`, `tasks/`, `scripts/`, `CLAUDE.md`, `WORKER-RULES.md`, `opencode.json` unless the task names the file. Never weaken an Acceptance block. If a fixture or test looks wrong, stop and ask with the exact mismatch.
- Decode only fields the lll contract names; ignore unknown fields; never invent fields.
- Only read files inside this directory.
- Numbers in briefs are approximate; do not trim or pad to hit one.

## Asking the director
When you need a decision, or are stuck after two attempts at the same problem:
1. Write the question in NOTES.md under "Questions".
2. Post it and remember the comment id:
   `id=$(lll issue comment KEY --team VIS "@director <question, with the exact error or the two options you see>" --json | jq -r .id)`
   Also mark the issue as waiting: `lll issue update KEY --team VIS --add-label needs-director` (when the answer arrives: `--remove-label needs-director`).
   Who answers is not your concern: `@director` is a role, not a model.
3. Do any part of the task that does not depend on the answer.
4. Then wait for the answer (it will contain the text `@inkling`):
   `lll issue watch KEY --team VIS --until @inkling --after "$id" --timeout 1200`
   It prints the answer and exits 0. If it exits 1 (20 minutes, no answer), record that in NOTES.md and stop.

## Finish
1. Run the task's whole Acceptance block (or `scripts/gate.sh NNN`) and show the output. It must end with `GATE-NNN-PASSED`.
2. `lll issue comment KEY --team VIS 'Done. <one line: what you could not verify>'` (single quotes, no backticks).
3. Stop. `scripts/worker.sh` runs the gate again, reports the result on the issue and moves it to in-review; do not change its state yourself.
4. End with a short list of what you could not verify yourself. You cannot see the UI; say so for view tasks.
