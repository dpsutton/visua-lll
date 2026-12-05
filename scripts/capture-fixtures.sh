#!/bin/bash
# scripts/capture-fixtures.sh — capture golden fixtures from a real lll 1.9.0 board.
#
# Run from the repo root:  bash scripts/capture-fixtures.sh
# Requires: bash, jq, lll 1.9.0, and agent-inkling.env for identity (never printed,
# copied or committed — this script reads it to authenticate and nothing else).
#
# Captures into the scratch team "FIX" (created here), never team VIS.
# Rerunning this script adds more data to team FIX (label, project, issues).
#
# Part 1: seed data — one label, one project, >= 5 issues across states/priorities,
#         one with label + project, one child, one blocked, one claimed, two comments
#         and one decision doc linked to one issue.
# Part 2: fixtures/*.json — stdout of each command saved as-is; the two error fixtures
#         are the LAST LINE of stderr of the failing command (kept real, not shortened).
# Part 3: fixtures/sessions/basic/ — snapshot-t0.json, events.ndjson (watcher output),
#         views/<seq>.json (one per event line), snapshot-t1.json, watch-stderr.txt.
#         README.md is written by this script at the end.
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
# FIX may already exist (the workspace Admin may create it; bots cannot).
# Only create it when missing.
team_exists() {
  lll team list --json | jq -e ".items[] | select(.key==\"$TEAM\")" > /dev/null 2>&1
}
if team_exists; then
  echo "team FIX already exists; keeping it"
else
  echo "creating team FIX (bot-inkling needs an Admin to grant this)"
  lll team create "$TEAM" -n "Fixtures"
fi

echo "== Part 1: seed data =="
lll label create bug -c "#d73a4a" --team "$TEAM" --json > /dev/null
lll project create Alpha --team "$TEAM" --json > /dev/null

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

# C cannot start until B is done (read the keys from the create output above)
lll issue block "$ID_C" "$ID_B" --team "$TEAM" > /dev/null

# Claim one issue (B — the labelled one), two comments on A, one decision doc linked to A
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
lll issue view "$ID_A" --json --team "$TEAM" > "$FIXTURES/issue-view.json"
lll claim list --json --team "$TEAM" > "$FIXTURES/claim-list.json"
lll comment list --json --team "$TEAM" > "$FIXTURES/comment-list.json"
lll doc list --json --team "$TEAM" > "$FIXTURES/doc-list.json"
lll search decision --json --team "$TEAM" > "$FIXTURES/search.json"

# Error fixtures: capture — the last line of stderr is the fixture. These commands
# fail on purpose; the script must not stop on them.
last_line_of_stderr() {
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

# Watcher: one event per line on stdout, status lines ("watch: ready", "watch: cursor v1.…")
# on stderr. Started before any write in this session, so t0 is a known-good starting point.
lll --json-errors watch --json --activity --team "$TEAM" \
  > "$EVENTS" 2> "$FIXTURES/watch-stderr.txt" &
WPID=$!

# Wait until the stream is ready; give up after ~15 seconds.
ready=""
for i in $(seq 1 75); do
  if grep -q '^watch: cursor' "$FIXTURES/watch-stderr.txt" 2>/dev/null; then ready=1; break; fi
  sleep 0.2
done
if [ -z "$ready" ]; then
  echo "watch did not become ready in 15s; watch-stderr.txt:" >&2
  cat "$FIXTURES/watch-stderr.txt" >&2 || true
  kill "$WPID" 2>/dev/null || true
  exit 1
fi

# Snapshot t0 — taken after the watcher is ready, before any write of the session.
lll issue list --json --limit 500 --team "$TEAM" > "$SESS/snapshot-t0.json"

# Wait about a second, then keep waiting until the stream stops growing (bounded).
wait_for_quiet() {
  local count prev attempts=0
  count=$(wc -l < "$EVENTS")
  while [ "$attempts" -lt 20 ]; do
    sleep 0.5
    prev=$count
    count=$(wc -l < "$EVENTS")
    if [ "$prev" = "$count" ]; then
      sleep 0.5
      if [ "$(wc -l < "$EVENTS")" = "$count" ]; then return 0; fi
    fi
    attempts=$((attempts + 1))
  done
  echo "  (note: stream still had events after 10s; capturing what arrived)" >&2
}

# For every NEW line after $1, read its seq and key and save the current view.
# A view whose issue is gone (exit 3) is recorded as {"gone":true,"key":"KEY"}.
capture_new_views() {
  local before=$1 count line_no key seq_no view_file
  count=$(wc -l < "$EVENTS")
  if [ "$count" -le "$before" ]; then return 0; fi
  for line_no in $(seq "$((before + 1))" "$count"); do
    key=$(sed -n "${line_no}p" "$EVENTS" | jq -r .key)
    seq_no=$(sed -n "${line_no}p" "$EVENTS" | jq -r .seq)
    if [ -z "$seq_no" ] || [ "$seq_no" = "null" ]; then
      echo "  (skipping line $line_no: no seq)" >&2
      continue
    fi
    if [ -z "$key" ] || [ "$key" = "null" ]; then
      echo "  (skipping seq $seq_no: event carries no key)" >&2
      continue
    fi
    view_file="$VIEWS/$(printf %06d "$seq_no").json"
    if lll issue view "$key" --json --team "$TEAM" > "$view_file" 2>/dev/null; then
      :
    elif [ $? -eq 3 ]; then
      # the issue no longer exists (delete event) — record it exactly
      jq -n --arg k "$key" '{gone:true,key:$k}' > "$view_file"
    else
      rm -f "$view_file"
      echo "  (skipping seq $seq_no: view for $key failed)" >&2
    fi
  done
}

# Run one write; wait for its events; capture a view per new event.
# The write's own stdout (the issue record) is discarded; errors go to stderr.
run_write() {
  local before
  before=$(wc -l < "$EVENTS")
  "$@" > /dev/null
  wait_for_quiet
  capture_new_views "$before"
}

# 1. create a new issue (todo)
SESSION_TMP=$(mktemp "${TMPDIR:-/tmp}/capture-fixtures.XXXXXXXX.json")
before=$(wc -l < "$EVENTS")
lll issue create "Session issue — todo" -b "Created by the recorded session." \
  --state todo --team "$TEAM" --json > "$SESSION_TMP"
SESSION_NEW=$(jq -r .key "$SESSION_TMP")
rm -f "$SESSION_TMP"
wait_for_quiet
capture_new_views "$before"

# 2. update its title
run_write lll issue update "$SESSION_NEW" --title "Session issue (renamed)" --team "$TEAM"

# 3. move it to in-progress
run_write lll issue start "$SESSION_NEW" --team "$TEAM"

# 4. claim it
run_write lll issue claim "$SESSION_NEW" --team "$TEAM"

# 5. comment on it
run_write lll issue comment "$SESSION_NEW" "A comment on the session issue." --team "$TEAM"

# 6. renew the claim
run_write lll issue claim "$SESSION_NEW" --renew --team "$TEAM"

# 7. add the label
run_write lll issue update "$SESSION_NEW" --add-label bug --team "$TEAM"

# 8. release the claim
run_write lll issue release "$SESSION_NEW" --team "$TEAM"

# 9. close it
run_write lll issue close "$SESSION_NEW" --team "$TEAM"

# 10. create a second new issue, then delete it
SESSION_TMP=$(mktemp "${TMPDIR:-/tmp}/capture-fixtures.XXXXXXXX.json")
before=$(wc -l < "$EVENTS")
lll issue create "Session issue 2 — to be deleted" -b "Created then deleted again." \
  --state todo --team "$TEAM" --json > "$SESSION_TMP"
SESSION_NEW2=$(jq -r .key "$SESSION_TMP")
rm -f "$SESSION_TMP"
wait_for_quiet
capture_new_views "$before"

run_write lll issue delete "$SESSION_NEW2" --yes --team "$TEAM"

# Snapshot t1 — after every write settled; the watcher is then stopped.
lll issue list --json --limit 500 --team "$TEAM" > "$SESS/snapshot-t1.json"
kill "$WPID" 2>/dev/null || true
wait "$WPID" 2>/dev/null || true

echo "== README.md =="
SERVER_URL=$(lll whoami --json 2>/dev/null | jq -r .server 2>/dev/null || echo "?")

cat > "$FIXTURES/README.md" << README_EOF
# Fixtures

Captured:   $(date '+%Y-%m-%d %H:%M:%S %z')
CLI:        $(lll --version 2>&1 | head -1)
Server:     $SERVER_URL
Team:       FIX (scratch team created by this script; rerunning this script adds more data to team FIX)

All files are real, unedited CLI output captured by scripts/capture-fixtures.sh.
No tokens or identities are stored here (agent-inkling.env holds the identity; it is never captured).

| File | Produced by |
|------|-------------|
| team-list.json | \`lll team list --json\` |
| whoami.json | \`lll whoami --json\` |
| member-list.json | \`lll member list --json\` |
| issue-list.json | \`lll issue list --json --limit 500 --team $TEAM\` |
| issue-list-empty.json | \`lll issue list --json --search zzzz-no-such-title --team $TEAM\` |
| issue-view.json | \`lll issue view $ID_A --json --team $TEAM\` (the issue with two comments and the linked doc) |
| claim-list.json | \`lll claim list --json --team $TEAM\` |
| comment-list.json | \`lll comment list --json --team $TEAM\` |
| doc-list.json | \`lll doc list --json --team $TEAM\` |
| search.json | \`lll search decision --json --team $TEAM\` |
| error-not-found.json | last line of stderr: \`lll --json-errors issue view FIX-99999 --json\` |
| error-network.json | last line of stderr: \`LLL_URL=http://127.0.0.1:9 lll --json-errors issue list --json --team $TEAM\` |
| watch-stderr.txt | stderr of the watcher (stdout goes to sessions/basic/events.ndjson) |
| sessions/basic/snapshot-t0.json | \`lll issue list --json --limit 500 --team $TEAM\`, after the watcher was ready, before the writes |
| sessions/basic/events.ndjson | stdout of \`lll --json-errors watch --json --activity --team $TEAM\` |
| sessions/basic/snapshot-t1.json | same command as snapshot-t0, after all writes |
| sessions/basic/views/*.json | \`lll issue view <key> --json --team $TEAM\`, captured right after the event named that key; a view whose issue no longer exists is \`{"gone":true,"key":"..."}\` |
README_EOF

for view_file in "$VIEWS"/*.json; do
  [ -f "$view_file" ] || continue
  seq_no=$(basename "$view_file" .json)
  view_key=$(jq -r .key "$view_file" 2>/dev/null)
  if [ -n "$view_key" ] && [ "$view_key" != "null" ]; then
    printf '| sessions/basic/views/%s.json | `lll issue view %s --json --team %s` (seq %s) |\n' \
      "$seq_no" "$view_key" "$TEAM" "$seq_no" >> "$FIXTURES/README.md"
  else
    printf '| sessions/basic/views/%s.json | view capture failed or issue gone (seq %s) |\n' \
      "$seq_no" "$seq_no" >> "$FIXTURES/README.md"
  fi
done

echo "== done =="
