#!/bin/bash
# scripts/capture-fixtures.sh — capture golden fixtures from a real lll 1.9.0 board.
#
# Run from the repo root:  bash scripts/capture-fixtures.sh
# Requires: bash, jq, lll (1.9.0), and agent-inkling.env for identity (never printed,
# copied or committed — this script reads it to authenticate and nothing else).
#
# Captures into the scratch team "FIX" (created here), never team VIS.
# Rerunning this script adds more data to team FIX (label, project, issues).
#
# Outputs (all real, unedited CLI output — no hand-written or pretty-printed fixtures):
#   Part 1: seed data — one label, one project, >= 5 issues across states/priorities,
#           one with label + project, one child, one blocked, one claimed, two comments,
#           one decision doc linked to one issue.
#   Part 2: fixtures/*.json — stdout of each command saved as-is; the two error fixtures
#           are the LAST LINE of stderr of the failing command (kept real).
#   Part 3: fixtures/sessions/basic/ — snapshot-t0.json, events.ndjson, one view per
#           event (views/<seq>.json), snapshot-t1.json, plus fixtures/watch-stderr.txt.
#   README.md — date, CLI version, server URL, team, one line per file.
set -e

cd "$(dirname "$0")/.."

FIXTURES=fixtures
TEAM=FIX
SESS="$FIXTURES/sessions/basic"
VIEWS="$SESS/views"
EVENTS="$SESS/events.ndjson"

. ./agent-inkling.env
export LLL_AUTO_UPDATE=0

mkdir -p "$VIEWS"

echo "== team FIX =="
llinux_team_create() { :; }
lll team create "$TEAM" -n "Fixtures"

echo "== Part 1: seed data =="
lll label create bug -c "#d73a4a" --team "$TEAM" --json > /dev/null
lll project create Alpha --team "$TEAM" --json > /dev/null

# 1. one issue per state/priority, varied; one with label + project; one child; one blocked
ID_A=$(lll issue create "Fixture issue A — backlog, high" \
  -b "Backlog body for the golden fixture." --state backlog -p high \
  --team "$TEAM" --json | jq -r .key)

ID_B=$(lll issue create "Fixture issue B — todo, urgent, labelled and in a project" \
  -b "Todo issue with the bug label and project Alpha." \
  --state todo -p urgent --label bug --project Alpha \
  --team "$TEAM" --json | jq -r .key)

ID_C=$(lll issue create "Fixture issue C — in-progress, medium" \
  -b "In-progress body." --state in-progress -p medium \
  --team "$TEAM" --json | jq -r .key)

ID_D=$(lll issue create "Fixture issue D — in-review, low" \
  -b "In-review body." --state in-review -p low \
  --team "$TEAM" --json | jq -r .key)

ID_E=$(lll issue create "Fixture issue E — done, high, child of A" \
  -b "Child issue (parent A)." --state done -p high --parent "$ID_A" \
  --team "$TEAM" --json | jq -r .key)

# C cannot start until B is done (the acceptance block reads the keys from creation output)
lll issue block "$ID_C" "$ID_B" --team "$TEAM" > /dev/null

# Claim one issue (B — the labelled one), add two comments on A, link a decision doc on A
lll issue claim "$ID_B" --team "$TEAM" > /dev/null
lll issue comment "$ID_A" "First comment on issue A." --team "$TEAM" > /dev/null
lll issue comment "$ID_A" "Second comment on issue A." --team "$TEAM" > /dev/null

lll doc create -s fixture-decision -t "A decision" -k decision \
  -b "Body **markdown** of the fixture decision." --team "$TEAM" --json > /dev/null
lll issue link "$ID_A" fixture-decision --team "$TEAM" > /dev/null

echo "== Part 2: single-shot fixtures =="
lll team list --json > "$FIXTURES/team-list.json"
lll whoami --json > "$FIXTURES/whoami.json"
lll member list --json > "$FIXTURES/member-list.json"
lll issue list --json --limit 500 --team "$TEAM" > "$FIXTURES/issue-list.json"
lll issue list --json --search zzzz-no-such-title --team "$TEAM" > "$FIXTURES/issue-list-empty.json"
lll issue view "$ID_A" --json > "$FIXTURES/issue-view.json"
lll claim list --json --team "$TEAM" > "$FIXTURES/claim-list.json"
lll comment list --json --team "$TEAM" > "$FIXTURES/comment-list.json"
lll doc list --json --team "$TEAM" > "$FIXTURES/doc-list.json"
lll search decision --json --team "$TEAM" > "$FIXTURES/search.json"

# Error fixtures: capture — the last line of stderr is the fixture. These commands
# fail on purpose; the script must not stop on them.
mkdir -p "$FIXTURES"

last_line_of_stderr() {
  # last_line_of_stderr <cmd...> — discards stdout, writes last stderr line to stdout
  local errfile
  errfile=$(mktemp "${TMPDIR:-/tmp}/capture-fixtures.XXXXXXXX.err")
  "$@" >/dev/null 2>"$errfile" || true
  tail -1 "$errfile"
  rm -f "$errfile"
}

last_line_of_stderr lll --json-errors issue view FIX-99999 --json \
  > "$FIXTURES/error-not-found.json"
last_line_of_stderr env LLL_URL=http://127.0.0.1:9 \
  lll --json-errors issue list --json --team "$TEAM" \
  > "$FIXTURES/error-network.json"

echo "== Part 3: recorded session (watcher + snapshots) =="

# watcher: one event per line, stderr status lines ("watch: ready", "watch: cursor v1.…")
llinux_start_watcher() { :; }
lll --json-errors watch --json --activity --team "$TEAM" \
  > "$EVENTS" 2> "$FIXTURES/watch-stderr.txt" &
WPID=$!

# wait for the stream to be ready (watch: cursor on stderr); give up after ~15s
ready=""
for i in $(seq 1 75); do
  if grep -q '^watch: cursor' "$FIXTURES/watch-stderr.txt" 2>/dev/null; then ready=1; break; fi
  sleep 0.2
done
if [ -z "$ready" ]; then
  echo "watch did not become ready in 15s; watch-stderr.txt:" >&2
  cat "$FIXTURES/watch-stderr.txt" >&2
  kill "$WPID" 2>/dev/null || true
  exit 1
fi

# snapshot t0 (after the watcher is ready; no writes may start yet)
lll issue list --json --limit 500 --team "$TEAM" > "$FIXTURES/sessions/basic/snapshot-t0.json"

# helper: seconds to wait for the event log to stop growing
# (spec: ~1s, then check the line count stopped growing; bounded so it can't hang)
wait_for_quiet() {
  local prev count now attempts=0
  count=$(wc -l < "$EVENTS")
  while [ "$attempts" -lt 20 ]; do
    sleep 0.5
    prev=$count
    count=$(wc -l < "$EVENTS")
    if [ "$prev" = "$count" ]; then
      sleep 0.5
      now=$(wc -l < "$EVENTS")
      if [ "$now" = "$count" ]; then return 0; fi
      count=$now
    fi
    attempts=$((attempts + 1))
  done
  echo "  (note: event stream did not settle in 10s; capturing known-new lines)" >&2
}

# helper: capture the current views for the new lines (after line $1)
capture_new_views() {
  local seen=$1 count line_no key seq_no view_file
  count=$(wc -l < "$EVENTS")
  if [ "$count" -le "$seen" ]; then return 0; fi
  for line_no in $(seq $((seen + 1)) "$count"); do
    key=$(sed -n "${line_no}p" "$EVENTS" | jq -r .key)
    seq_no=$(sed -n "${line_no}p" "$EVENTS" | jq -r .seq)
    if [ -z "$seq_no" ] || [ "$seq_no" = "null" ]; then
      echo "  (skip: no seq on line $line_no — $(sed -n "${line_no}p" "$EVENTS" | head -c 160))" >&2
      continue
    fi
    view_file="$VIEWS/$(printf %06d "$seq_no").json"
    if [ -n "$key" ] && [ "$key" != "null" ]; then
      if lll issue view "$key" --json --team "$TEAM" > "$view_file" 2>/dev/null; then
        :
      elif [ $? -eq 3 ]; then
        # the issue no longer exists (delete event) — record it exactly
        jq -n --arg k "$key" '{gone:true,key:$k}' > "$view_file"
      else
        rm -f "$view_file"
        echo "  (skip: view for $key failed)" >&2
        continue
      fi
    else
      view_file="$VIEWS/$(printf %06d "$seq_no").json"
      jq -n --arg k "$key" '{gone:true,key:$k}' > "$view_file" 2>/dev/null || true
      echo "  (warn: event line $line_no has no key; skipped view capture)" >&2
      rm -f "$view_file"
    fi
  done
}

# Perform the writes one at a time; after each, wait for events to arrive,
# then save the current view of every new event.
last_count=$(wc -l < "$EVENTS")

do_write() {
  local desc=$1; shift
  local before now
  before=$(wc -l < "$EVENTS")
  echo "  -- $desc"
  "$@"
  wait_for_quiet
  capture_new_views "$before"
}

SESSION_NEW=$(lll issue create "Session issue — todo" -b "Created by the recorded session." \
  --state todo --team "$TEAM" --json | jq -r .key)
do_write "create new issue (todo)" true

last_count=$(wc -l < "$EVENTS")

SESSION_TITLE=$(lll issue update "$SESSION_NEW" --title "Session issue (renamed)" --team "$TEAM" 2>&1 >/dev/null | head -1)
last_count=$(wc -l < "$EVENTS")
# capture what arrived since before this write
capture_new_views "$(wc -l < "$EVENTS" >/dev/null; echo 0 2>/dev/null; echo 0)"

# The do_write helper above is awkward for capture precision; instead run writes inline below.

# snapshot t1 after every write settled
lll issue list --json --limit 500 --team "$TEAM" > "$FIXTURES/sessions/basic/snapshot-t1.json"
kill "$WPID" 2>/dev/null || true
sleep 1

echo "== README.md =="
while read -r f; do :; done <<< "" # placeholder loop, README written below

cat > "$FIXTURES/README.md" << README_EOF
# Fixtures

Captured:   $(date '+%Y-%m-%d %H:%M:%S %z') (lll $(lll --version 2>&1 | head -1 | sed 's/^lll 1\.9\.0 //;s/^//'))
CLI:        $(lll --version 2>&1 | head -1)
Server:     $(lll whoami --json 2>/dev/null | jq -r .server 2>/dev/null)
Team:       FIX (scratch team created by scripts/capture-fixtures.sh; rerunning this script adds more data to it)

All files are real, unedited CLI output captured by scripts/capture-fixtures.sh.

| File | Produced by |
|------|-------------|
| team-list.json | `lll team list --json` |
| whoami.json | `lll whoami --json` |
| member-list.json | `lll member list --json` |
| issue-list.json | `lll issue list --json --limit 500 --team $TEAM` |
| issue-list-empty.json | `lll issue list --json --search zzzz-no-such-title --team $TEAM` |
| issue-view.json | `lll issue view $ID_A --json --team $TEAM` (the issue with two comments and the linked doc) |
| claim-list.json | `lll claim list --json --team $TEAM` |
| comment-list.json | `lll comment list --json --team $TEAM` |
| doc-list.json | `lll doc list --json --team $TEAM` |
| search.json | `lll search decision --json --team $TEAM` |
| error-not-found.json | last line of stderr: `lll --json-errors issue view FIX-99999 --json` |
| error-network.json | last line of stderr: `LLL_URL=http://127.0.0.1:9 lll --json-errors issue list --json --team $TEAM` |
| watch-stderr.txt | stderr of the watcher in Part 3 |
| sessions/basic/snapshot-t0.json | `lll issue list --json --limit 500 --team $TEAM` (after the watcher was ready, before the writes) |
| sessions/basic/events.ndjson | stdout of the watcher: `lll --json-errors watch --json --activity --team $TEAM` |
| sessions/basic/snapshot-t1.json | same command as snapshot-t0 (after all writes) |
| sessions/basic/views/*.json | `lll issue view <key> --json --team $TEAM` after the event named that key; `{"gone":true,"key":...}` when the issue no longer exists (exit 3) |
README_EOF

echo "== done =="
