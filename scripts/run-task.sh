#!/usr/bin/env bash
# Coordinator (a script, not a model): run the worker on one task, then its gate,
# and write tasks/NNN.status. The director runs this in the background and is woken when it exits.
#   scripts/run-task.sh NNN                  first run
#   scripts/run-task.sh NNN "correction…"    same worker session, with a follow-up message
set -u
n="${1:?usage: run-task.sh NNN [message]}"; cd "$(dirname "$0")/.."
task=$(ls tasks/"$n"-*.md 2>/dev/null | head -1); [ -n "$task" ] || { echo "no task $n"; exit 2; }
msg="${2:-Read $task and follow its \"Worker prompt\" section exactly. Start now.}"
mkdir -p .runs; log=".runs/$n-$(date +%Y%m%dT%H%M%S).log"
timeout "${WORKER_TIMEOUT:-5400}" opencode2 run --auto --session "ses_visua_task_$n" --title "visua-lll task $n" "$msg" >"$log" 2>&1
worker=$?
scripts/gate.sh "$n" >".runs/$n.gate.log" 2>&1; gate=$?
{
  [ $gate -eq 0 ] && echo PASSED || echo FAILED
  echo "task: $task"; echo "worker_exit: $worker (124 = timed out)"; echo "gate_exit: $gate"
  echo "head: $(git rev-parse --short HEAD)"; echo "dirty: $(git status --porcelain | wc -l | tr -d ' ') files"
  echo "worker_log: $log"; echo "--- worker log (tail)"; tail -15 "$log"
  echo "--- gate output (tail)"; tail -30 ".runs/$n.gate.log"
} > "tasks/$n.status"
cat "tasks/$n.status"
