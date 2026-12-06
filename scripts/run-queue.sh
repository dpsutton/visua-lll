#!/usr/bin/env bash
# Runway: run queued tasks back to back without waiting for the orchestrator.
#   scripts/run-queue.sh NNN [NNN …]
# For each task: copy .queue/NNN/ over the repo (its prepared brief, stubs and tests), commit,
# tag task-NNN-base, run scripts/run-task.sh NNN. Stops at the first task whose status is not PASSED.
# The orchestrator reviews accepted tasks afterwards (gate rerun, diff, snapshots) and closes their issues.
set -u
cd "$(dirname "$0")/.."
for n in "$@"; do
  if [ -d ".queue/$n" ]; then
    rsync -a ".queue/$n/" ./ && rm -rf ".queue/$n"
    if ! swift build --build-tests >/dev/null 2>&1; then echo "queue: task $n stubs/tests do not compile; stopping"; exit 1; fi
    git add -A Sources Tests tasks docs fixtures scripts Package.swift 2>/dev/null
    git commit -q -m "orchestrator: queue task $n (brief, stubs, acceptance tests)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" || true
  fi
  ls tasks/"$n"-*.md >/dev/null 2>&1 || { echo "queue: no brief for task $n; stopping"; exit 1; }
  git tag -f "task-$n-base" >/dev/null
  scripts/run-task.sh "$n" >/dev/null
  head -1 "tasks/$n.status" | grep -q PASSED || { echo "queue: task $n did not pass; stopping"; head -3 "tasks/$n.status"; exit 1; }
  echo "queue: task $n PASSED"
done
echo "queue: all done"
