# Decisions

Newest last. Each entry: what, why, and what would make us revisit it. Facts marked *(source)* come from reading lll at `da0d2ce`, not from the contract, and are to be confirmed by the captured fixtures.

## D1. "Dumb viewer over the CLI" is the default, not a hard invariant (Dan, 2026-12-05)

Every value shown should come from `lll … --json`. Exceptions are allowed when the CLI has no way to answer, and each is listed here. Current exceptions: D3.

## D2. A board is (API URL, team key), addressed by environment

Commands run with `LLL_URL=<url>` and `--team KEY`, from the home directory, with `LLL_TOKEN`, `LLL_TEAM`, `LLL_WEB_URL`, `LLL_SORT`, `LLL_AGENT` removed and `LLL_AUTO_UPDATE=0` set.

- Why not "a board is a directory": addressing by URL needs no project checkout, and one server can hold several teams. Verified: `LLL_URL=http://127.0.0.1:8090 lll team list --json` from an unrelated directory returns the team with no token supplied.
- Why strip the variables: they outrank file config, so a stray one in the app's environment would point every board at the same place.
- Why `LLL_AUTO_UPDATE=0`: otherwise a read can start a background `brew upgrade lll` *(source)*.
- The app never reads or passes tokens; the CLI resolves them by URL from `logins.toml` or `lll.toml`.

## D3. Discovery reads server URLs from lll's config files (exception to D1)

`logins.toml` keys and `lll.toml`'s `url` give the servers; `lll team list --json` per server gives the boards.

- Why: Dan wants local boards to appear without setup. No command lists the servers this machine is logged in to.
- Containment: one parser in `LLLCore`, one reader in `LLLClient`; if the files are missing or unparseable, discovery returns nothing and manual add still works.
- Revisit: if lll gains a command for this (worth asking Bryan for, e.g. `lll login list --json`), use it and delete the file read.
- The app does not start or stop lll servers in v1. A board whose server is down shows as offline.

## D4. Watch events trigger a refetch; the app does not rebuild issues from event records

On an event naming an issue, the app runs `lll issue view KEY --json` and replaces that issue. An `issues` `delete` removes it.

- Why: the event's `record` is the raw stored record, not the contract issue object: no `claim`, no `*_name` fields; comment and claim `create` records carry only the fields that were set, without timestamps; cascaded comment deletes never arrive under a team scope *(source)*. Rebuilding issues from that means name lookups, claim tracking and cleanup rules in the app, all resting on shapes the contract does not cover.
- Cost: one short-lived `lll` process per changed issue, coalesced. Event volume on a board is low (a claim renews at most when someone asks; expiry is 24 h).
- Consequence for the invariant: "snapshot(t0) + events == snapshot(t1)" is tested with the refetched views recorded alongside the events.
- Rebuilding the whole board state (a full re-list) is always an acceptable answer (Dan, 2026-12-05): when in doubt (many pending keys, a decode failure, a restart, anything surprising) the session re-snapshots rather than trying to be clever.
- Revisit: if the resource task shows refetching is noticeable on a busy board, merge contract-covered fields from the event as an optimisation.

## D5. Tree and blocked status are derived, not stored

`Issue` keeps `parent` and `blocked_by` only; `parent_ref`, `children_refs`, `children_summary` are not decoded.

- Why: those fields on issue A change when issue B changes, but the event names only B. Storing them would leave A stale under D4. Deriving them from the issues map is always consistent.
- Limit: a parent or blocker in another team is not in the map, so it shows as an unresolved id.

## D6. "Waiting for me" in v1

An issue counts when it is `in-review` and its creator, assignee or claim holder is me or a bot I own; or (later) when it has an open ask addressed to me.

- Why: lll 1.9.0 has no mentions, inbox or `--mine`; asks exist only in unreleased lll *(source)*, so those fields decode as optional and the rule switches on by itself when they appear.
- "Me" is `lll whoami --json` for that server. Bots are members with `kind == "bot"`; mine when `owner == me.id`.
- Revisit after Dan has used it for a few days; this is the rule most likely to need tuning.

## D7. Comments are loaded per issue, not in the snapshot

- Why: `lll comment list` returns every comment on the team in id order with no time bound *(source)*. The activity view is fed by the watch stream instead, so it starts empty at launch and fills as things happen.
- Revisit: if an empty activity view at launch is annoying, seed it from `lll activity --json`.

## D8. The watch runs with no filters, and is supervised

- Why no filters: under `--state`, `--label` and the like, events on deleted issues (the delete included) are dropped *(source)*.
- Why supervised: the CLI reconnects a lost stream itself, but exits on any HTTP error while reading events, on a refused cursor (exit 1 or 2) and on a dead token (exit 6, mid-stream without a JSON diagnostic) *(source)*. The session maps exit code and diagnostic reason to respawn, resnapshot or needs-login (table in ARCHITECTURE.md).
- The cursor is kept in memory only: a fresh launch takes a fresh snapshot, so there is nothing to resume from.
- Unknown topics are ignored: `--activity` also emits `asks` and `evidence` *(source)*.

## D9. Three targets, Swift 5 language mode, macOS 14+

- `LLLClient` is separate from the app so process code can be tested against a fake `lll` script without launching a UI.
- Swift 5 language mode on the Swift 6 toolchain: strict-concurrency errors are a known way for the worker to lose an hour, and this app's concurrency is simple.
- macOS 14 for `@Observable` and `FileHandle.bytes.lines`.

## D10. Read-only in v1

No claim, comment or close from the app. It keeps the app free of write paths and of `LLL_AGENT` questions; the web board and CLI already do writes.

## D11. Dark only, in mb-env Workbench's style (Dan, 2026-12-05)

The app forces a dark appearance and uses mb-env Workbench's palette and layout idiom (`docs/DESIGN.md`): a fixed-width custom sidebar of roomy rows instead of `NavigationSplitView` + `List`.

- Why: Dan's first look at the system-styled window found the sidebar cramped (board names truncated to one letter) and asked for dark mode sooner; he pointed at mb-env as the look he already uses and likes.
- Why custom instead of system sidebar: `List` rows in a split-view sidebar are squeezed by the system and cannot take the bordered-card styling.
- Revisit: a light variant only if someone asks for it.

## D12. Remote servers: one lll config home per server (research, 2026-12-05)

Adding a remote server creates `~/.config/visua-lll/servers/<id>/` and runs `lll --json-errors login --url URL --token -` with `LLL_CONFIG_HOME` set to it and the token on stdin. Every later command for that server runs with that `LLL_CONFIG_HOME`, with a neutral working directory.

- Why: verified by experiment against a containerised lll 1.9.0: `lll login --url NEW` in the normal config silently replaces the existing login, while separate config homes are fully isolated (two watched two servers at once). lll's own error text recommends this.
- The CLI stores the token; the app stores only the id, the URL and chosen team keys. Removing a server deletes its folder.
- Failures: exit 6 `not_authenticated` (bad token), 1 `network_error`, 2 `usage`; a failed login writes nothing.
- Recommended identity: `lll invite create --team KEY --read-only`, token from "Show my CLI login"; 365 days, not refreshable. The browser-only `board_token` link does not work with the CLI.
- Details and test rig: comment on VIS-21.

## D13. Notifications through rules and external hooks, no embedded scripting (Dan + director, 2026-12-05)

Built-in rules with switches cover common cases; anything else runs as an executable in `~/.config/visua-lll/hooks/` that receives events as JSON on stdin and may print a JSON line asking the app to notify, chime or bounce. Why: keeps the app free of third-party runtimes while giving any language (Lua included) full power. Milestone M5.

## D14. The config home travels with the builder, not the board (planner, task 013)

`LLLCommandBuilder` gains `configHome: String?`; `with(configHome:)` derives a per-server builder, and `make` sets `LLL_CONFIG_HOME` when it is non-nil. `BoardRef` stays (API URL, team key). `Workbench.Entry` carries `serverID` (the remote server a board came through, nil for the machine's own login) for display and removal.

- Why the builder: `BoardSession` and `BoardClient` already take a builder, so nothing below `Workbench` changes and every existing test stays valid; `Discovery.boards(urls:builder:)` is simply called once per builder. Putting the home on `BoardRef` would have changed its identity (`url#team`) or left two refs for one board.
- Limit: one server reached through two config homes would collide on `BoardRef.id`; the app model has no such case (a server is reached either by the machine's own login or by one added server).
- App state: one JSON file, `~/.config/visua-lll/config.json` (`AppConfig`: folders, remote servers, hidden boards, order), written only when the user changes something; `VISUA_LLL_CONFIG_HOME` overrides the directory for tests and snapshots. Folder boards store what `lll config get url|team` answered in that folder and re-ask on every refresh.
- Plain-language state text lives in `LLLCore.Plain`, so the exact sentences are tested once and every view shows the same words.

## D15. The graph is layered by blocked_by only; parent edges are drawn, not layered. (planner, 2026-12-05)

Layer = longest path from the roots over `blocks` edges; order within a layer = priority rank then number (as `columns` sorts); cycles are broken by Kahn's algorithm with a cut at the smallest sort key, the cut edges flagged `cycle`. Why: blocked_by is the dependency the view exists to show; a parent is a grouping, and the common "epic blocked by its own subtasks" pattern would make every parent/child pair a two-cycle if both kinds moved nodes. Unblock counts: `direct` = issues for which this one is the only blocker still open; `transitive` = the cascade that follows if each freed issue is finished in turn (issues that also wait for something else never count; a missing blocker never resolves). Revisit: group children next to their parent within a layer if real boards look scattered.

## D16. Work flows through the lll board (Dan, 2026-12-05) — superseded by D18

How lll is meant to be used, in Dan's words: **a semaphore with an activity log.** Claims grant exclusive work and show who holds what; comments, findings and decisions record what happened. lll does not schedule or assign: people and external tools launch workers, and each worker chooses what to take. Our scripts are that external tooling.

Until now the board mirrored state kept by the orchestrator (roadmap, task files, status files, script exits); only worker questions really ran through lll. From now on the board is the queue and the record:

- A task is ready for the worker when its issue is open, all its blockers are done (lll's own readiness), and it carries the label `agent-ready`. The issue description names the brief: `Brief: tasks/NNN-name.md`. Order among ready tasks is lll's: `lll issue next` (priority, age, most-unblocking).
- `scripts/worker.sh` (bot-inkling) loops: `lll issue next --label agent-ready --exclude-label needs-director --claim --wait`, start, run the agent on the brief, run the gate, comment the result, move to in-review (pass) or label `gate-failed` (fail), release the claim. It holds no plan of its own.
- `scripts/wake-orchestrator.sh` wakes the orchestrator on board events only: an `@director` comment or an issue entering in-review. Accepting is closing the issue (no forced release: the worker released it). A correction is a comment containing `@inkling correction: …` plus re-adding `agent-ready` and removing `gate-failed`.
- Dependencies are recorded as blocked-by edges when issues are created; the orchestrator no longer sequences tasks itself, it only marks them ready.
- Why: lll's promise is agent coordination through the board. With the board as the queue, anyone can restart the loop from the board alone, and a second worker (VIS-27) is a second `worker.sh`.
- Replaces: `scripts/run-task.sh` and `scripts/run-queue.sh` (kept for reference), `tasks/NNN.status` files, `.queue/` staging.

## D17. Hooks: envelope, delivery and safety (planner, 2026-12-05)

- Each hook in `~/.config/visua-lll/hooks/` (executable files only; none means off) receives one JSON line per event on stdin: `{"v":1,"board","team","name","kind":"watch"|"derived","event"}`. Watch events keep lll's snake_case fields; derived events carry `type` plus their fields.
- Hooks receive every derived event regardless of the rule switches: the switches govern the app's own actions; hooks decide for themselves.
- A hook may print reply lines `{"title","body","notify","sound","bounce"}`; they become the same `RuleAction`s the built-in rules use.
- Safety: 10 s timeout (SIGKILL), 64 KiB output cap, at most 4 hooks at once, never on the main thread; a failing hook is shown in Settings with its last status and never stops the app. The app ignores SIGPIPE so a hook that exits without reading stdin cannot kill it.
- Spec: tasks/027-hooks.md.

## D18. No coordinator: independent agents on the board (Dan, 2026-12-05)

The builder and the planner/reviewer are independent sessions with their own identities (`bot-inkling` as `builder`, `bot-planner` as `planner`). Each takes work with `lll issue next --claim` or by claiming from a filtered list, and leaves everything on the board. The handshake is labels, following lll's own recipes: `brief-ready` (the builder may take it), state `in-review` (the reviewer takes it), `handed-back` (the planner looks again), `planning` (a brief is being written), `needs-plan`. Questions are comments addressed to the other agent until lll ships `issue ask`.

- Why: lll documents independent workers that choose their own work, with an optional reactive coordinator that never assigns. Our day-one loop (an orchestrator marking issues `agent-ready`, launching and accepting) put a scheduler on top of a semaphore.
- Replaces D16's scripts: `worker.sh`, `wake-orchestrator.sh`, `run-task.sh`, `run-queue.sh` stay in scripts/ for reference; the standing prompts are `agents/builder.md` and `agents/planner.md`.
