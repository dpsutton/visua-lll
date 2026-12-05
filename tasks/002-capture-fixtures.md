# 002: capture golden fixtures

Status: accepted · lll issue VIS-5 · independent of task 001 (no Swift) · review notes at the bottom

## Goal
`scripts/capture-fixtures.sh` plus the files it produced in `fixtures/`: real JSON from lll 1.9.0 for every shape the app decodes, and one recorded session that proves decision D4 (snapshot + refetch-per-event equals a later snapshot).

## Context the worker needs
- `docs/ARCHITECTURE.md` sections "Data flow per board" and "Tests"; `docs/DECISIONS.md` D2, D4.
- `reference/lll-cli-contract.md` for what the commands print (do not study it at length; run the commands).
- A live board is at `http://127.0.0.1:8090`; `agent-inkling.env` holds the identity.

## Priorities (in order)
1. Fixtures are real, unedited CLI output. Never hand-write or tidy a fixture.
2. The recorded session passes the fold check in the Acceptance block.
3. The script is readable and rerunnable by someone else. Robustness beyond that is not needed.

## Latitude
Issue titles and bodies, script structure, how long to pause between writes, extra fixtures beyond the required list.

## Tools to use
`bash`, `jq`, `lll`. No Python, no other tools.

## Acceptance (mechanical)
```sh
set -e
cd fixtures
for f in team-list whoami member-list issue-list issue-list-empty issue-view claim-list comment-list doc-list search error-not-found error-network; do jq -e . "$f.json" >/dev/null || { echo "bad or missing $f.json"; exit 1; }; done
jq -e '.items|length>=5' issue-list.json >/dev/null
jq -e '[.items[]|select(.claim!=null)]|length>=1' issue-list.json >/dev/null
jq -e '[.items[]|select(.label_names|length>0)]|length>=1' issue-list.json >/dev/null
jq -e '[.items[]|select(.parent!="")]|length>=1' issue-list.json >/dev/null
jq -e '.items==[] and .totalItems==0' issue-list-empty.json >/dev/null
jq -e '(.comments|length>=2) and (.docs+.findings|length>=1)' issue-view.json >/dev/null
jq -e '[.items[]|select(.kind=="bot")]|length>=1' member-list.json >/dev/null
jq -e '.error.reason=="not_found" and .error.exit_code==3' error-not-found.json >/dev/null
jq -e '.error.reason=="network_error" and .error.exit_code==1' error-network.json >/dev/null
grep -q '^watch: ready' watch-stderr.txt && grep -q '^watch: cursor v1\.' watch-stderr.txt
test -s README.md
if grep -rIlE 'LLL_TOKEN=|board_token=' .; then echo "token-like text in fixtures"; exit 1; fi
s=sessions/basic
jq -e . $s/snapshot-t0.json $s/snapshot-t1.json >/dev/null
jq -es 'length>=12 and (map(.topic)|unique|contains(["claims","comments","issues"])) and (map(select(.topic=="issues" and .action=="delete"))|length>=1) and all(.cursor|startswith("v1."))' $s/events.ndjson >/dev/null
for seq in $(jq -r .seq $s/events.ndjson); do test -s $s/views/$(printf %06d $seq).json || { echo "no view for seq $seq"; exit 1; }; done
jq -en --slurpfile t0 $s/snapshot-t0.json --slurpfile t1 $s/snapshot-t1.json '
  def norm: {key,title,state,priority,assignee,labels,parent,claim:(if .claim then .claim.id else null end)};
  def bykey: map({(.key):norm})|add // {};
  [inputs] as $views
  | (reduce $views[] as $v ($t0[0].items|bykey; if $v.gone then del(.[$v.key]) else .[$v.key]=($v|norm) end))
    == ($t1[0].items|bykey)' $s/views/*.json >/dev/null || { echo "FOLD MISMATCH: t0 + views != t1"; exit 1; }
cd .. && bash -n scripts/capture-fixtures.sh
echo GATE-002-PASSED
```

## Worker prompt (paste into opencode2)

```text
You are implementing task 002 of visua-lll: capture real JSON fixtures from the lll CLI. There is no Swift in this task; it is a bash script plus the files it produces. Work in the current directory. Only read files inside this directory.

Read first: tasks/002-capture-fixtures.md (the Acceptance block is the definition of done), then docs/ARCHITECTURE.md sections "Data flow per board" and "Tests", and docs/DECISIONS.md D2 and D4.

Your first action, within a minute: add a "Task 002" section to NOTES.md (create the file if missing; up to about 15 lines: plan and what you are unsure of). Then run the first lll command below and look at its output. If you notice you have been reasoning for a while without a tool call, stop, write your thinking into NOTES.md, and run something. In this task almost every question is answered faster by running an lll command than by thinking.

Board access. A real lll 1.9.0 server is running locally. In every shell command, first run:
  . ./agent-inkling.env; export LLL_AUTO_UPDATE=0
That sets your identity (bot-inkling). Never print, copy or commit that file or its values.
When you start: `lll issue start VIS-5 --team VIS && lll issue claim VIS-5 --team VIS`.

IMPORTANT: capture into a scratch team named FIX, never into team VIS (VIS is the project's own board). Create it once: `lll team create FIX -n "Fixtures"`. Pass `--team FIX` on every command that creates or lists data.

What matters most, in order:
1. Fixtures are real, unedited CLI output. Never write or edit a fixture by hand, never pretty-print or reorder it. If a command's output surprises you, keep it and note the surprise in NOTES.md.
2. The recorded session passes the fold check in the Acceptance block.
3. The script is readable. It does not need to be robust or idempotent; say in fixtures/README.md that rerunning adds more data to team FIX.

Deliverables:
A. scripts/capture-fixtures.sh (bash, uses lll and jq only) that performs everything below.
B. The files it produced, committed, under fixtures/.
C. fixtures/README.md, written by the script: date, `lll --version` output, the server URL, team FIX, and one line per file saying which command produced it.

Part 1: seed data in team FIX (the script does this with lll commands).
- one label (`lll label create bug -c "#d73a4a" --team FIX`) and one project (`lll project create Alpha --team FIX`)
- at least 5 issues with `lll issue create "title" -b "body" --team FIX --json` in different states (`--state backlog|todo|in-progress|in-review|done`), different priorities (`-p high` etc.), one with `--label bug --project Alpha`, one child (`--parent FIX-1`), one blocked (`lll issue block FIX-3 FIX-2`)
- claim one issue: `lll issue claim FIX-2`
- two comments on one issue: `lll issue comment FIX-1 "text"`
- one decision doc linked to that issue: `lll doc create -s fixture-decision -t "A decision" -k decision -b "Body **markdown**" --team FIX` then `lll issue link FIX-1 fixture-decision`
Issue keys may differ from these examples; read the key from each create's `--json` output (`jq -r .key`).

Part 2: single-shot fixtures (stdout of each command saved as-is):
  fixtures/team-list.json          lll team list --json
  fixtures/whoami.json             lll whoami --json
  fixtures/member-list.json        lll member list --json
  fixtures/issue-list.json         lll issue list --json --limit 500 --team FIX
  fixtures/issue-list-empty.json   lll issue list --json --search zzzz-no-such-title --team FIX
  fixtures/issue-view.json         lll issue view FIX-1 --json      (the issue with comments and the linked doc)
  fixtures/claim-list.json         lll claim list --json --team FIX
  fixtures/comment-list.json       lll comment list --json --team FIX
  fixtures/doc-list.json           lll doc list --json --team FIX
  fixtures/search.json             lll search decision --json --team FIX
  fixtures/error-not-found.json    the LAST LINE of stderr from: lll --json-errors issue view FIX-99999 --json
  fixtures/error-network.json      the LAST LINE of stderr from: LLL_URL=http://127.0.0.1:9 lll --json-errors issue list --json --team FIX
Note `--json-errors` goes immediately after `lll`. Those two commands fail on purpose (exit 3 and exit 1); the script must not stop on them.

Part 3: one recorded session in fixtures/sessions/basic/.
a. Start the watcher in the background:
     lll --json-errors watch --json --activity --team FIX > fixtures/sessions/basic/events.ndjson 2> fixtures/watch-stderr.txt &
   Wait until fixtures/watch-stderr.txt contains a line starting with "watch: cursor" (loop with `sleep 0.2`; give up after about 15 seconds).
b. Save snapshot-t0.json: `lll issue list --json --limit 500 --team FIX`.
c. Perform these writes one at a time. After EACH write, wait for the event lines to arrive (about 1 second, then check the line count of events.ndjson stopped growing), then for every NEW line in events.ndjson read its `seq` and `key` with jq and save the current view of that issue to views/<seq as 6 digits>.json:
     lll issue view KEY --json > views/000123.json
   If that view command exits 3 (the issue no longer exists), write exactly {"gone":true,"key":"KEY"} instead (use jq -n to produce it). One event line = one view file. Some writes produce two or three event lines; handle each line.
   The writes, in this order:
     1. create a new issue (todo)
     2. update its title (`lll issue update KEY --title "…"`)
     3. move it to in-progress (`lll issue start KEY`)
     4. claim it (`lll issue claim KEY`)
     5. comment on it
     6. renew the claim (`lll issue claim KEY --renew`)
     7. add the label (`lll issue update KEY --add-label bug`)
     8. release the claim (`lll issue release KEY`)
     9. close it (`lll issue close KEY`)
    10. create a second new issue, then delete it (`lll issue delete KEY2 --yes`)
d. Save snapshot-t1.json (same command as t0). Then stop the watcher (`kill` its pid).
The session must end with at least 12 event lines covering topics issues, comments and claims, including one issues delete. If you get fewer, look at events.ndjson and NOTES.md your finding before changing anything.

The fold check in the Acceptance block replays your views over snapshot-t0 and requires the result to equal snapshot-t1. If it fails, the cause is almost always a view captured too early or matched to the wrong event; fix the script's waiting, never the fixture files. If you believe lll itself is inconsistent, stop and ask (below) with the exact mismatch.

Your call (decide and move on): titles and bodies, script layout, pause lengths, extra fixtures beyond this list.

Rules:
- Do only this task. Ideas go in NOTES.md under "Later". No Swift, no Package.swift changes.
- Never edit files under docs/, reference/, tasks/, or CLAUDE.md, WORKER-RULES.md, opencode.json. Never edit the Acceptance block or weaken it.
- Any claim about lll's behaviour must be checked with a command; in NOTES.md mark each "verified (how)" or "assumed".
- Write down in NOTES.md, under "Observed", anything about the real output that differs from reference/lll-cli-contract.md or from docs/ARCHITECTURE.md (for example which event lines each write produced). This list is valuable; keep it to facts you saw.
- Fixtures must contain no token. Do not capture `lll config list`, `bot create` output or the env file.
- Commit after each green step, staging only files you created or changed, by path (never `git add -A` or `git add .`).

Steps (each ends with something you run and show):
1. NOTES.md; create team FIX; run two or three of the commands by hand to see real output.
2. Script parts 1 and 2; run it; `jq -e . fixtures/*.json`. Commit.
3. Script part 3; run it; show `jq -c '[.seq,.topic,.action,.key]' fixtures/sessions/basic/events.ndjson`. Commit.
4. Run the whole Acceptance block from tasks/002-capture-fixtures.md and show its output. It must end with GATE-002-PASSED. Then `lll issue update VIS-5 --team VIS --state in-review`.

If you need a decision or are stuck after two attempts at the same problem: write the question in NOTES.md under "Questions", then post it:
  . ./agent-inkling.env && lll issue comment VIS-5 --team VIS "@director <question, with the exact output or the two options you see>"
Carry on with any part that does not depend on the answer; if nothing is left, stop and say you are waiting. Answers arrive as comments on VIS-5.

Done means: the Acceptance block passes and you have shown its output. Finish with a short list of what you could not verify.
```

## Review notes (director)
- 2026-12-05: brief error. It told the worker to `lll team create FIX`; bots cannot manage teams (exit 4). Worker asked after two attempts, as instructed; director created FIX with the human identity. Lesson: verify every command in a brief with the worker's own identity.
- 2026-12-05: accepted. Gate rerun: GATE-002-PASSED. 13 real events (issues, comments, claims; one delete); fold t0+views==t1 holds, confirming D4 on real lll. Event shapes match the source research (raw records, claim create without timestamps, renew with empty changes, assignee update after claim create and after release).
- Gate bug found by the worker: a bare `! grep` is not fatal under `set -e`. Fixed here; all later gates use `if …; then exit 1; fi`.
- The worker asked twice, both times correctly, and did the non-blocked parts while waiting.
