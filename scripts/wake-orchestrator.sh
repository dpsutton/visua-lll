#!/usr/bin/env bash
# Exit (waking the orchestrator) on the next board event that needs it (decision D16):
# an @director comment, an issue moving to in-review, or a gate-failed label being added.
#   scripts/wake-orchestrator.sh [CURSOR]   resume after CURSOR so nothing is missed
cd "$(dirname "$0")/.." && . ./agent-fable.env
mkdir -p .runs; fifo=".runs/wake.$$.fifo"; rm -f "$fifo"; mkfifo "$fifo"
lll watch --json --activity --team VIS ${1:+--after "$1"} >"$fifo" 2>/dev/null &
wpid=$!
trap 'kill $wpid 2>/dev/null; rm -f "$fifo"' EXIT
exec 3< <(jq --unbuffered -c 'select(.author_name!="bot-fable")
   | select((.topic=="comments" and .action=="create" and ((.record.body // "")|contains("@director")))
         or (.topic=="issues" and .changes.state.to=="in-review"))
   | {cursor,key,author_name,topic,state:.changes.state.to,body:(.record.body // "")[0:600]}' <"$fifo")
IFS= read -r line <&3 && printf '%s\n' "$line"
