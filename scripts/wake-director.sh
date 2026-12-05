#!/usr/bin/env bash
# Exit (waking the director session) on the next @director comment on the VIS board.
#   scripts/wake-director.sh [CURSOR]   resume after CURSOR so nothing is missed
# The watcher is killed as soon as one match is printed; a plain `… | head -1` would
# not exit until the watcher's NEXT write, which delayed a wake-up by 20 minutes once.
cd "$(dirname "$0")/.." && . ./agent-fable.env
mkdir -p .runs; fifo=".runs/wake.$$.fifo"; rm -f "$fifo"; mkfifo "$fifo"
lll watch --json --activity --team VIS ${1:+--after "$1"} >"$fifo" 2>/dev/null &
wpid=$!
trap 'kill $wpid 2>/dev/null; rm -f "$fifo"' EXIT
exec 3< <(jq --unbuffered -c 'select(.author_name!="bot-fable" and .topic=="comments" and .action=="create" and ((.record.body // "")|contains("@director")))
     | {cursor,key,author_name,body:.record.body}' <"$fifo")
IFS= read -r line <&3 && printf '%s\n' "$line"
