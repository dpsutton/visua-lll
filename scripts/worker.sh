#!/usr/bin/env bash
# The worker loop, driven by the lll board (decision D16). Runs as bot-inkling.
#   scripts/worker.sh [--once]
# Forever: take the next ready issue labelled agent-ready (lll picks it and claims it atomically),
# run the coding agent on the brief named in the issue, run the gate, report on the issue, repeat.
# The board is the queue and the record; this script holds no plan of its own.
set -u
cd "$(dirname "$0")/.."
. ./agent-inkling.env; export LLL_AUTO_UPDATE=0 LLL_AGENT=worker
once=${1:-}
while :; do
  key=$(lll issue next --team VIS --label agent-ready --exclude-label needs-director --claim --wait 6h 2>/dev/null) || { [ -n "$once" ] && exit 0; continue; }
  json=$(lll issue view "$key" --team VIS --json)
  brief=$(printf '%s' "$json" | jq -r '.description' | grep -oE 'tasks/[0-9]{3}-[a-z0-9-]+\.md' | head -1)
  if [ -z "$brief" ] || [ ! -f "$brief" ]; then
    lll issue comment "$key" --team VIS "@director worker.sh: no brief found (expected 'Brief: tasks/NNN-name.md' in the description)." >/dev/null
    lll issue update "$key" --team VIS --add-label needs-director >/dev/null; lll issue release "$key" --team VIS >/dev/null; continue
  fi
  n=$(basename "$brief" | cut -c1-3)
  git rev-parse -q --verify "refs/tags/task-$n-base" >/dev/null || git tag "task-$n-base"   # first attempt sets the base; corrections keep it
  lll issue start "$key" --team VIS >/dev/null 2>&1
  # corrections from the director arrive as comments containing '@inkling correction'
  fix=$(printf '%s' "$json" | jq -r '[.comments[] | select(.body | contains("@inkling correction"))] | last | .body // empty')
  msg="Read $brief and follow its \"Worker prompt\" section exactly. Your lll issue is $key; it is already claimed and started for you. Start now."
  [ -n "$fix" ] && msg="Continue task $n ($brief, issue $key). The director's correction: $fix"
  mkdir -p .runs; log=".runs/$n-$(date +%Y%m%dT%H%M%S).log"
  timeout "${WORKER_TIMEOUT:-5400}" opencode2 run --auto --session "ses_visua_task_$n" --title "visua-lll task $n" "$msg" >"$log" 2>&1
  if scripts/gate.sh "$n" >".runs/$n.gate.log" 2>&1; then
    lll issue comment "$key" --team VIS "Gate passed at $(git rev-parse --short HEAD). GATE-$n-PASSED. Worker log: $log" >/dev/null
    lll issue update "$key" --team VIS --state in-review --remove-label agent-ready >/dev/null
  else
    tailtxt=$(tail -12 ".runs/$n.gate.log" | tr -d '\033' | cut -c1-200)
    lll issue comment "$key" --team VIS "@director Gate FAILED for task $n at $(git rev-parse --short HEAD). Last lines:
$tailtxt" >/dev/null
    lll issue update "$key" --team VIS --remove-label agent-ready --add-label gate-failed >/dev/null
  fi
  lll issue release "$key" --team VIS >/dev/null 2>&1
  [ -n "$once" ] && exit 0
done
