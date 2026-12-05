# Fixtures

Captured:   2026-12-05 15:59:09 -0600
CLI:        lll 1.9.0
Server:     http://127.0.0.1:8090
Team:       FIX (scratch team created by this script; rerunning this script adds more data to team FIX)

All files are real, unedited CLI output captured by scripts/capture-fixtures.sh.
No tokens or identities are stored here (agent-inkling.env holds the identity; it is never captured).

| File | Produced by |
|------|-------------|
| team-list.json | `lll team list --json` |
| whoami.json | `lll whoami --json` |
| member-list.json | `lll member list --json` |
| issue-list.json | `lll issue list --json --limit 500 --team FIX` |
| issue-list-empty.json | `lll issue list --json --search zzzz-no-such-title --team FIX` |
| issue-view.json | `lll issue view FIX-1 --json --team FIX` (the issue with two comments and the linked doc) |
| claim-list.json | `lll claim list --json --team FIX` |
| comment-list.json | `lll comment list --json --team FIX` |
| doc-list.json | `lll doc list --json --team FIX` |
| search.json | `lll search decision --json --team FIX` |
| error-not-found.json | last line of stderr: `lll --json-errors issue view FIX-99999 --json` |
| error-network.json | last line of stderr: `LLL_URL=http://127.0.0.1:9 lll --json-errors issue list --json --team FIX` |
| watch-stderr.txt | stderr of the watcher (stdout goes to sessions/basic/events.ndjson) |
| sessions/basic/snapshot-t0.json | `lll issue list --json --limit 500 --team FIX`, after the watcher was ready, before the writes |
| sessions/basic/events.ndjson | stdout of `lll --json-errors watch --json --activity --team FIX` |
| sessions/basic/snapshot-t1.json | same command as snapshot-t0, after all writes |
| sessions/basic/views/*.json | `lll issue view <key> --json --team FIX`, captured right after the event named that key; a view whose issue no longer exists is `{"gone":true,"key":"..."}` |
| sessions/basic/views/000042.json | `lll issue view FIX-6 --json --team FIX` (seq 000042) |
| sessions/basic/views/000043.json | `lll issue view FIX-6 --json --team FIX` (seq 000043) |
| sessions/basic/views/000044.json | `lll issue view FIX-6 --json --team FIX` (seq 000044) |
| sessions/basic/views/000045.json | `lll issue view FIX-6 --json --team FIX` (seq 000045) |
| sessions/basic/views/000046.json | `lll issue view FIX-6 --json --team FIX` (seq 000046) |
| sessions/basic/views/000047.json | `lll issue view FIX-6 --json --team FIX` (seq 000047) |
| sessions/basic/views/000048.json | `lll issue view FIX-6 --json --team FIX` (seq 000048) |
| sessions/basic/views/000049.json | `lll issue view FIX-6 --json --team FIX` (seq 000049) |
| sessions/basic/views/000050.json | `lll issue view FIX-6 --json --team FIX` (seq 000050) |
| sessions/basic/views/000051.json | `lll issue view FIX-6 --json --team FIX` (seq 000051) |
| sessions/basic/views/000052.json | `lll issue view FIX-6 --json --team FIX` (seq 000052) |
| sessions/basic/views/000053.json | `lll issue view FIX-7 --json --team FIX` (seq 000053) |
| sessions/basic/views/000054.json | `lll issue view FIX-7 --json --team FIX` (seq 000054) |
