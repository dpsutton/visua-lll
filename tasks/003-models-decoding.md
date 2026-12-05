# 003: LLLCore models and lenient decoding

Status: accepted · lll issue VIS-6 · review notes at the bottom

## Goal
`LLLCore` can decode every lll JSON shape the app uses, from the real fixtures, without ever throwing on a missing key, a `null`, or an empty date.

## Context the worker needs
- `Tests/LLLCoreTests/AcceptanceDecodingTests.swift`: the director's acceptance test. It defines the public API by use. Do not edit it.
- `fixtures/` (real output; look at the files with `jq`), `fixtures/README.md`.
- `reference/lll-cli-contract.md` sections "The issue object", "Other records", "Structured diagnostics", "Watch events".
- `docs/ARCHITECTURE.md` section "State and reducer" (only for which fields exist).

## Priorities (in order)
1. The acceptance test passes unchanged.
2. Decoding is lenient everywhere, by one shared set of helpers (not copy-pasted per type).
3. Small: only the types and fields listed in the prompt.

## Latitude
File layout inside `Sources/LLLCore`, helper names, extra tests of your own.

## APIs to use
`Decodable` with hand-written `init(from:)` and explicit `CodingKeys`; `KeyedDecodingContainer.decodeIfPresent` wrapped in `try?`; `ISO8601DateFormatter`; `JSONDecoder` (no `keyDecodingStrategy`, no `dateDecodingStrategy`).

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
out=$(swift test 2>&1) || { echo "$out" | tail -40; exit 1; }
echo "$out" | tail -3
echo "$out" | grep -Eq 'Suite "?AcceptanceDecoding"? passed'
if ! git diff --quiet task-003-base HEAD -- Package.swift fixtures Tests/LLLCoreTests/AcceptanceDecodingTests.swift; then echo "Package.swift, fixtures or the acceptance test changed since task-003-base"; exit 1; fi
if [ -n "$(git status --porcelain -- Package.swift fixtures Tests/LLLCoreTests/AcceptanceDecodingTests.swift)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit|WebKit)|Process\(|URLSession|FileManager' Sources/LLLCore; then echo "LLLCore must stay pure"; exit 1; fi
if grep -rn 'convertFromSnakeCase' Sources; then echo "use explicit CodingKeys"; exit 1; fi
echo GATE-003-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 003 of visua-lll: the data models and JSON decoding in the pure library target LLLCore. Follow tasks/PROTOCOL.md (read it first; it has the start, working, asking and finishing rules). Your lll issue is VIS-6.

Then read: tasks/003-models-decoding.md, and Tests/LLLCoreTests/AcceptanceDecodingTests.swift. That test file is the specification: it shows every type, property and function you must provide, and the exact values expected from the real fixtures in fixtures/. You may not edit it or anything in fixtures/. Right now it does not compile; your job is to make it compile and pass.

What matters most, in order:
1. `swift test` passes with the acceptance test unchanged.
2. Decoding is lenient everywhere, through one small shared set of helpers.
3. Keep it small: only the types and fields below. Decode only fields the lll contract names; ignore everything else in the JSON (expand, collectionId, origin, sort, work_*, future fields).

Types to create in Sources/LLLCore (all `public`, all `Equatable` and `Sendable`, all with public properties; all Decodable with a hand-written `init(from:)`):

- `enum LLLJSON` with `static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T` (a plain `JSONDecoder()`; no key or date strategies).
- `struct ListEnvelope<Item>` (Decodable when Item is): `items: [Item]`, `page`, `perPage`, `totalItems`, `totalPages` (Int; these four JSON keys are camelCase exactly as written), `nextCursor: String?` (JSON key `next_cursor`; nil when missing or empty).
- `enum IssueState`: cases `backlog, todo, inProgress, inReview, done, cancelled, unknown(String)`; `init(rawValue: String)` (never fails) and `rawValue` ("in-progress", "in-review", …); `var isOpen: Bool` (false only for done and cancelled).
- `struct Claim`: `id, member, holder, agent: String`; `claimed, renewed: Date?`.
- `struct Issue`: `id, key, team, title, description, assignee, assigneeName, creator, creatorName, project, projectName, parent, emoji, refs: String`; `number, priority: Int`; `state: IssueState`; `labels, labelNames, blockedBy: [String]`; `created, updated, lastActivity: Date?`; `claim: Claim?`. JSON keys are snake_case (`assignee_name`, `label_names`, `blocked_by`, `last_activity`, …). Do NOT add parent_ref, children_refs or children_summary (decision D5).
- `struct Comment`: `id, issue, author, authorName, authorKind, agent, body: String`; `serverRecord: Bool`; `created, updated: Date?`.
- `struct Doc`: `id, slug, title, kind, body, area, confidence: String`.
- `struct IssueRef`: `id, key, title: String`; `state: IssueState`.
- `struct IssueDetail`: `issue: Issue`, `comments: [Comment]`, `docs: [Doc]`, `findings: [Doc]`, `blockedByRefs: [IssueRef]`. It decodes from ONE JSON object: build `issue` with `try Issue(from: decoder)` on the same decoder, then read the extra keys (`comments`, `docs`, `findings`, `blocked_by_refs`) from a keyed container.
- `struct Member`: `id, name, email, kind, owner: String`.
- `struct Identity` (from `lll whoami --json`): `id, name, kind, server, team: String`.
- `struct Team`: `id, key, name, accent, emoji: String`; `archived: Bool`.
- `struct SearchHit`: `group, kind, title, state: String`; `score: Double`; `snippets: [Snippet]` where `Snippet` has `label: String`, `lines: [String]`.
- `struct Diagnostic`: `reason: String`, `exitCode: Int`, `httpStatus: Int`; plus `static func parse(stderr: String) -> Diagnostic?` which looks at the LAST non-empty line of the text and returns the diagnostic if that line is JSON of the form {"error":{"reason":…,"exit_code":…,"http_status":…}}, otherwise nil.
- `enum JSONValue`: `null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])`, Decodable via `decoder.singleValueContainer()` trying each kind (check `decodeNil()` first, then Bool, Double, String, array, object).
- `struct Change`: `from: JSONValue`, `to: JSONValue` (a missing key or JSON null becomes `.null`).
- `struct WatchEvent`: `cursor, topic, action, key, author, authorName, authorKind, agent: String`; `seq: Int`; `created: Date?`; `changes: [String: Change]`; `recordID: String?` (the `id` inside the JSON `record` object, nil if absent); plus `static func parse(line: String) -> WatchEvent?` which returns nil for an empty line, for non-JSON, and for JSON without a non-empty `cursor` or `topic`.

Leniency rule (applies to every field of every type): a missing key, a JSON null, or a value of the wrong type never throws. Strings default to "", Ints to 0, Bools to false, arrays to [], dictionaries to [:], dates and optional structs to nil. Numbers may arrive as 2 or 2.0; accept both for Int fields. Write this ONCE as a small extension on `KeyedDecodingContainer`, for example:

    extension KeyedDecodingContainer {
        func str(_ key: Key) -> String { (try? decodeIfPresent(String.self, forKey: key)) ?? "" }
        func int(_ key: Key) -> Int { … try Int, then Double … ?? 0 }
        func bool(_ key: Key) -> Bool { … }
        func list<T: Decodable>(_ key: Key) -> [T] { (try? decodeIfPresent([T].self, forKey: key)) ?? [] }
        func date(_ key: Key) -> Date? { LLLDate.parse(str(key)) }
        func opt<T: Decodable>(_ key: Key) -> T? { (try? decodeIfPresent(T.self, forKey: key)) ?? nil }
    }

(`try? decodeIfPresent(...)` gives a double optional; `?? ""` or `?? nil` flattens it. Let the compiler guide you.) With these, each `init(from:)` is one line per field and cannot throw except for `decoder.container(keyedBy:)` itself.

Dates: `enum LLLDate { static func parse(_ s: String) -> Date? }`. Input is RFC3339 UTC, usually with milliseconds ("2026-10-08T03:02:11.982Z"), sometimes without ("2026-10-08T03:02:11Z"), sometimes with a space instead of T ("2026-10-08 03:02:11.982Z"), sometimes "". Replace the first space with "T", then try `ISO8601DateFormatter` with `formatOptions = [.withInternetDateTime, .withFractionalSeconds]`, then one with `[.withInternetDateTime]`. "" gives nil. Create the two formatters once (static lets).

Your call (decide and move on): how many files and their names, helper names, whether to add more tests of your own (a few are welcome; put them in a new file, not in the acceptance file).

Not in this task: BoardState, reducer, planner, attention rules, anything in LLLClient or the app, claim-list and comment-list bulk shapes. Put ideas under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-6. Look at two fixtures with jq (for example `jq '.items[0] | keys' fixtures/issue-list.json`).
2. LLLJSON, LLLDate, the container helpers, IssueState, Claim, Issue, ListEnvelope. `swift build`. Commit.
3. The remaining record types (Comment, Doc, IssueRef, IssueDetail, Member, Identity, Team, SearchHit). `swift build`. Commit.
4. JSONValue, Change, WatchEvent, Diagnostic. `swift build`. Commit.
5. `swift test`. Fix failures one at a time; each failure message names the exact expectation. Commit when green.
6. `scripts/gate.sh 003` must end with GATE-003-PASSED. Then finish as PROTOCOL.md says.

If an expectation in the acceptance test seems wrong against the fixture, do not change either: show the fixture value with jq and ask the director (PROTOCOL.md, "Asking the director").
```

## Review notes (director)
- 2026-12-05: accepted at a2bc362 + director fix. All 10 acceptance tests passed on the worker's first complete implementation; one shared lenient helper file, explicit CodingKeys, core stays pure.
- Two director failures cost about 20 minutes of wall-clock: (1) the acceptance test used `Issue` and `Comment` unqualified, which collide with Swift Testing's own types; fixed with module-level typealiases in TestSupport.swift. Lesson: compile director-owned tests against stubs before handing them over. (2) wake-director.sh used `| head -1`, which does not exit until the watcher's next write, so the question never reached me; rewritten to kill the watcher on first match.
- Worker behaviour: stopped correctly, waited the full 20 minutes, recorded everything. One comment was garbled by zsh backticks; briefs now say to single-quote comment text.
