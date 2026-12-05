#!/usr/bin/env bash
# Run the Acceptance block of tasks/NNN-*.md. Exit 0 only if it prints GATE-NNN-PASSED.
set -u
n="${1:?usage: gate.sh NNN}"; cd "$(dirname "$0")/.."
task=$(ls tasks/"$n"-*.md 2>/dev/null | head -1); [ -n "$task" ] || { echo "no task $n"; exit 2; }
block=$(awk '/^## Acceptance/{a=1} a&&/^```sh/{f=1;next} f&&/^```/{exit} f' "$task")
[ -n "$block" ] || { echo "no Acceptance block in $task"; exit 2; }
out=$(bash -c "$block" 2>&1); code=$?
printf '%s\n' "$out"
[ $code -eq 0 ] && printf '%s\n' "$out" | grep -q "^GATE-$n-PASSED$"
