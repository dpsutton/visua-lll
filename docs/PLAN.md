# visua-lll: a native macOS viewer for lll

Origin: Dan, 2026-12-05: lll's web board is nice, "but that makes it hard to alt-tab to. Let's make a mac native app to visualize. Super light on system resources, easy to find in the alt-tab."

Related: [[lll-adoption]] (lll = Bryan's board, `~/projects/work/lll`, CLI contract in `docs/cli-contract.md`), [[fable-directed-workers]] (a good spec-then-worker build).

## Principles

- **The CLI is the product; the app is a client.** Every value shown comes from lll's CLI contract (`--json`); the app has no lll logic of its own and never talks to the server directly. Same rule as mb-env and turnmeter.
- **A first-class Cmd-Tab citizen:** a regular Dock app (activation policy `.regular`, proper `.app` bundle with name + icon), not a menu-bar-only app (`LSUIElement` apps don't appear in Cmd-Tab). An optional menu bar extra is a bonus, not the main surface.
- **Super light:** native SwiftUI/AppKit only (no WebKit, no Electron); event-driven (no polling loop); idle CPU ≈ 0; target memory well under ~80MB; one child process.

## Data flow (snapshot + deltas)

- Snapshot on launch / reconnect: `lll issue list --json` (all pages), `lll claim list --json`, `lll comment list --json` (recent).
- Deltas: one long-lived `lll watch --json --activity` child; each line = an event. Keep the last cursor; on restart resume with `--after CURSOR` (same invariant as turnmeter attach: snapshot + subsequent events must equal a fresh snapshot).
- Details on demand: `lll issue view KEY --json` (with comments), `lll doc view SLUG` (findings/decisions, rendered as Markdown via AttributedString), `lll search <text>`.
- Errors: `lll --json-errors …` → show the diagnostic inline; reconnect with backoff if the watch child exits.

## Layout: workbench style, many projects at once

Dan, 2026-12-05: like his mb-env workbench, with multiple streams. Expect many projects running at once; riffling through browser tabs isn't fun, but a list in a side pane is.

- [ ] **Sidebar of boards/projects** (one per lll board or attached directory), always visible: name, live dot (watch connected), counts (in-progress · in-review · waiting for me), and which bots are active right now. Sorted by "needs attention", then recent activity.
- [ ] One click or ⌘↑/⌘↓ (and ⌘1–9) switches the main pane to that project; no tabs.
- [ ] Every listed project stays live: one `lll watch --json --activity` child per board, cheap enough to keep many open (measure: memory + idle CPU with ~10 boards). If that's too heavy, fall back to watching only boards with recent activity and refreshing the rest on selection.
- [ ] Add/remove projects from a directory picker (uses lll's attach config); remember the list and order.
- [ ] Dock badge = total "waiting for me" across all projects; the sidebar shows where.

## Views

- [ ] Board: columns by state (backlog / todo / in-progress / in-review / done), compact cards (key, title, assignee/bot, claim badge, labels).
- [ ] **My attention:** issues I own or claimed, comments waiting for me, bots' active claims ("what are my agents doing right now").
- [ ] Activity feed: the watch stream, human-readable, newest first.
- [ ] Issue detail: description, comments, evidence, linked findings/decisions.
- [ ] Keyboard-first: ⌘K search (`lll search`), ⌘1–3 views, arrow-key navigation.
- [ ] Optional macOS notifications for mentions/claims finished (off by default).

## Architecture

- [ ] SwiftPM, no Xcode project; targets: `LLLCore` (pure: JSON decoding of the contract's shapes, the event→state reducer, attention rules) + `VisuaLLL` app (thin: spawns `lll`, renders).
- [ ] Reducer is pure and tested like turnmeter's fold: `apply(state, event) -> state`.
- [ ] A bundling script producing `VisuaLLL.app` (Info.plist, icon) so it has a real name in Dock/Cmd-Tab; `swift build` + `swift test` must pass.

## Tests

- [ ] Decode golden JSON fixtures recorded from a real lll (issue object, list envelope, claim/comment lists, watch events, `--json-errors` diagnostic).
- [ ] Reducer: create/update/delete/claim/comment events produce the expected board.
- [ ] Property: snapshot(t0) + events(t0..t1) == snapshot(t1) for recorded sessions (the late-attach invariant).
- [ ] Resource budget check: idle CPU and resident memory measured after 10 minutes with an active board (documented numbers, not a unit test).

## How it gets built

- [ ] Fable (or Opus) writes `SPEC-visua-lll.md` from this plan + recorded fixtures; Inkling implements in visible steps (core + tests first, then the app shell); Dan is the eyes for UI review.
- [ ] Share with Bryan; maybe upstream as an lll companion.

## Open questions

- Does lll's watch stream cover claim and comment events fully (`--activity`), or does the app need periodic snapshot refreshes for some record types?
- Read-only first, or allow simple actions (claim, comment, close) via the CLI? Leaning read-only v1.
