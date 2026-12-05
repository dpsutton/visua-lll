#!/usr/bin/env bash
# Exit (waking the director session) on the next @director comment on the VIS board.
#   scripts/wake-director.sh [CURSOR]   resume after CURSOR so nothing is missed
cd "$(dirname "$0")/.." && . ./agent-fable.env
lll watch --json --activity --team VIS ${1:+--after "$1"} 2>/dev/null \
 | jq --unbuffered -c 'select(.author_name!="bot-fable" and .topic=="comments" and ((.record.body // "")|contains("@director")))
     | {cursor,key,author_name,body:.record.body}' | head -1
