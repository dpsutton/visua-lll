#!/usr/bin/env bash
# Live view of the headless worker: follows the newest run log, and moves on when a new task starts.
cd "$(dirname "$0")/.."
while :; do
  log=$(ls -t .runs/[0-9]*-2*.log 2>/dev/null | head -1)
  [ -z "$log" ] && { echo "no runs yet"; sleep 2; continue; }
  printf '\n\033[1m=== %s ===\033[0m\n' "$log"
  tail -n 40 -f "$log" & tp=$!
  while [ "$(ls -t .runs/[0-9]*-2*.log | head -1)" = "$log" ]; do sleep 2; done
  kill $tp 2>/dev/null
done
