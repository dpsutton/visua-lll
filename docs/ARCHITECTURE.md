# visua-lll architecture

Target: lll 1.9.0 (`reference/LLL_VERSION`). Reasons for each choice are in `docs/DECISIONS.md` (D-numbers below).

## Modules (SwiftPM, tools 6.0, Swift 5 language mode, macOS 14+)

| Target | Kind | Contains | May import |
|---|---|---|---|
| `LLLCore` | library, pure | models + lenient decoding, `BoardState`, the reducer, the watch-event planner, attention rules, invocation builder, login-file parser | Foundation (no `Process`, no file or network IO) |
| `LLLClient` | library | `LLLRunner` (one-shot commands), `WatchProcess` (long-lived child), `BoardSession` (per-board supervisor), `Discovery` (reads the config files) | LLLCore, Foundation |
| `VisuaLLL` | executable | SwiftUI app: `AppModel`, sidebar, board, attention, activity, issue detail | both; SwiftUI, AppKit. No WebKit |

Rule of thumb: if it can be tested without spawning a process, it lives in `LLLCore`.

## What a board is, and how the CLI is called

A board is `(apiURL, teamKey)` (D2). Every invocation is built by `LLLCore.Invocation`:

- executable: absolute path to `lll`, resolved once at launch (`/opt/homebrew/bin/lll`, `/usr/local/bin/lll`, then `PATH`)
- arguments: `--json-errors <noun> <verb> … --json --team KEY`
- environment: the parent's, minus `LLL_TOKEN`, `LLL_TEAM`, `LLL_WEB_URL`, `LLL_SORT`, `LLL_AGENT`; plus `LLL_URL=<apiURL>` and `LLL_AUTO_UPDATE=0`
- working directory: the user's home (never a project directory, so no `.lll.toml` is picked up)

The app never reads or passes a token; the CLI finds it by URL.

**Discovery (D3).** `Discovery` reads server URLs from `<config root>/lll/logins.toml` (keys) and `lll.toml` (`url`), where config root is `LLL_CONFIG_HOME`, else `XDG_CONFIG_HOME`, else `~/.config`. For each URL it runs `lll team list --json`; each team is a board. Manual add (directory picker) runs `lll config get url` and `lll config get team` in that directory. The app stores only the board list, order and hidden flags (`UserDefaults`).

## Data flow per board

```
            ┌─ lll issue list / member list / whoami ──► .snapshot ──┐
BoardSession│                                                        ├─► reduce(state, event) ─► BoardState ─► views
            └─ lll watch --json --activity ─► WatchEvent ─► plan() ──┤
                      (one child per board)        │                 │
                                                   └► refetch KEY ─► .issueFetched / .issueGone
```

**Snapshot.** `issue list --json --limit 500 --page N` until `page >= totalPages` (items carry claim and names), `member list --json` (to tell bots from people and find their owner), `whoami --json` (me). Comments, docs and evidence are not in the snapshot; they come from `issue view KEY --json` when an issue is opened.

**Deltas (D4).** A watch event is a notice, not data. `LLLCore.plan(event) -> [Effect]`:

| Event | Effects |
|---|---|
| `issues` + `delete`, record id present | `.remove(issueID: record.id)` |
| anything else with a non-empty `key` (unknown topics included) | `.refetch(key)` |
| empty `key` | none |

Every decoded event is also reduced as `.activity(event)` (the feed and `lastCursor`), independent of its effects.

`BoardSession` executes `.refetch` as `lll issue view KEY --json`: success gives `.issueFetched(issue)`, exit 3 gives `.issueGone(key)`. Refetches are coalesced: keys collect for about 150 ms, then are fetched one at a time; keys arriving meanwhile join the same pass, so results never apply out of order; more than 20 pending keys becomes one full snapshot instead.

**No-gap start.** Spawn the watch first; wait for `watch: ready` on its stderr; then take the snapshot. Events that arrive meanwhile queue and are planned after `.snapshot` is applied. Refetching is idempotent, so overlap is harmless.

## State and reducer (`LLLCore`)

```swift
struct BoardState: Equatable {
  var issues: [String: Issue]        // by record id
  var members: [String: Member]      // by record id
  var me: Identity?                  // whoami
  var activity: [WatchEvent]         // newest first, capped at 500
  var connection: Connection         // .connecting, .live, .reconnecting, .offline(Diagnostic?), .needsLogin
  var lastCursor: String?            // in memory only
}
enum BoardEvent {
  case snapshot(issues: [Issue], members: [Member], me: Identity?)   // replaces issues and members
  case issueFetched(Issue)           // upsert by id
  case issueGone(key: String)        // remove by key
  case issueRemoved(id: String)      // remove by id
  case activity(WatchEvent)          // prepend; set lastCursor
  case connection(Connection)
}
func reduce(_ state: BoardState, _ event: BoardEvent) -> BoardState
```

`Issue` decodes only fields the contract names, all leniently (missing key, `null` array and `""` date all tolerated; unknown enum values kept as `.unknown(String)`). It does **not** store `parent_ref`, `children_refs` or `children_summary`: tree and blocked status are derived from `parent` and `blocked_by` so that one issue's change never leaves another issue stale (D5).

**Derived, pure:** `columns(state)` (issues by state), `sidebarSummary(state)` (in-progress, in-review, waiting-for-me, active bots), `attention(state)`. Rules (D6):

- *waiting for me* = an `in-review` issue whose creator, assignee or claim holder is me or a bot I own (asks join this rule when lll ships them).
- *active bots* = distinct claim holders whose member `kind == "bot"`; "mine" when `owner == me.id`.
- Dock badge = sum of waiting-for-me over visible boards.

## Process lifecycle (`LLLClient.BoardSession`)

| Situation | Signal | Response |
|---|---|---|
| Start and every restart | — | spawn watch (with `--after lastCursor` if set, which refills the activity feed); on `watch: ready` take a fresh snapshot; `.live` |
| Stream hiccup, CLI retrying | stderr `realtime: … reconnecting` / `reconnected` | `.reconnecting` / `.live`; nothing else |
| Watch exits, network or server error | exit 1, reason `network_error` or `server_error` | `.offline`; respawn after 1, 2, 4 … 60 s (with jitter), keeping `lastCursor` |
| Watch exits, cursor refused | exit 1 reason `error`, or exit 2, when `--after` was passed | drop `lastCursor`, respawn, full snapshot |
| Not authenticated | exit 6 (with or without a diagnostic) | `.needsLogin`; no retry until the user retries or the app is re-activated |
| App quits or board removed | — | `terminate()` the child |

Backoff resets after a successful snapshot. No timers run while `.live`: the app is driven only by pipe readability, so idle CPU is the child's 30 s keepalive. Stdout is read line by line; a line that fails to decode is counted and skipped, never fatal.

**Ten boards** means ten idle `lll watch` children plus short-lived one-shot commands. Sessions for hidden boards are not started. If measurement (last task) shows the children are too heavy, the fallback is to watch only recently active boards and snapshot the rest on selection.

## Views (read-only in v1)

Sidebar (boards sorted by waiting-for-me, then last activity; live dot; counts; active bots; ⌘1–9, ⌘↑/⌘↓) and a main pane with three modes: Board (columns by state), Attention, Activity. Issue detail opens from any card (`issue view`; docs via `lll doc view SLUG --raw`, rendered with `AttributedString(markdown:)`). ⌘K runs `lll search TEXT --json`. Activation policy `.regular`; a bundling script produces `VisuaLLL.app`.

## Tests

| What | How |
|---|---|
| Decoding | golden files in `fixtures/` captured from a real 1.9.0 board; one test per shape, plus leniency cases (missing keys, `null`, `""` dates) |
| Reducer, planner, attention | table-driven unit tests on hand-built states |
| Late-attach invariant | recorded sessions in `fixtures/sessions/NAME/`: `snapshot-t0.json`, `events.ndjson`, `views/KEY-seq.json` (the `issue view` taken after each event), `snapshot-t1.json`. Folding t0 with the planned events and recorded views must equal t1 |
| Runner, watch, session | `LLLClient` tests against `fixtures/bin/fake-lll` (a shell script that replays fixture files, emits stderr status lines and exits with chosen codes) |
| Discovery | parser unit tests in core; file reading against a temp config root |
| Resources | manual: idle CPU and memory (app plus children) after 10 minutes with 10 boards, numbers recorded in `docs/` |
