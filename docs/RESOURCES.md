# Resources
Measured: 2026-12-05, macOS 27.2.1, Apple M1 Pro, lll 1.9.0, visua-lll 85223ee, release build
- Boards: 10 (one docker lll server, 10 teams), watch children: 10

## Numbers
| Phase | Total RSS MB median | Total RSS MB max | Total CPU % median | Total CPU % max | App RSS MB median | App CPU % median |
|---|---|---|---|---|---|---|
| Idle (5 min) | 249.1 MB | 281.1 MB | 0.0 % | 0.2 % | 72.0 MB | 0.0 % |
| Activity (5 min, one write every ~30 s) | 270.9 MB | 305.0 MB | 0.0 % | 24.4 % | 91.6 MB | 0.0 % |

Per watch child: about 17.7 MB RSS (idle median total minus app, divided by 10), 0.0 % CPU idle (total minus app, divided by 10; the only nonzero idle sample, 0.2 % total, was accounted for by the app). Child count was 10 in every sample, both phases; no one-shot `lll` children were caught in any sample (children count never rose above 10). App RSS varies within a phase (idle: 72.0 to 90.4 MB; activity: 75.9 to 94.1 MB); median reported.

Optional cross-check (cputime delta, idle phase): app 0.16 s over 300 s (~0.053 % of one core); each watch child 0.03 s over 300 s (~0.010 %); the 11 processes together consumed 0.46 s over 300 s (~0.15 % of one core), consistent with the medians above.

## Verdict
Idle CPU is 0.0 % median with a 0.2 % max, consistent with docs/PLAN.md's "idle CPU ≈ 0". The "well under ~80 MB" memory target was written for one child (app plus one watch child, ~72 MB app + ~18 MB child); with ten boards the total is about 249 MB median / 281 MB max — the per-child cost (~17.7 MB) is small, so the cost scales roughly with board count. Whether the ARCHITECTURE.md fallback ("watch only recently active boards") is needed is Dan's call, not this task's: the total breaches the old 80 MB target as expected for ten children, but the app is not inherently the cost. Report, do not decide.

## Setup
Ten boards = ten teams on one server, because what is measured is the Mac-side process tree (the app and its ten `lll watch` children plus short-lived one-shot commands); the server need not be on this Mac and is not measured. One docker rig with a random loopback port keeps the data and logins under one directory (`/tmp/visua-028-rig`), removes the container and the directory on `down`, and avoids `lll new` / `lll up` next to Dan's real ~/.config/lll (and the real server on 8090/8100): `lll new` writes ~/.config/lll/boards/<key> and a login beside Dan's real config, and `lll up` without a configured team asks on stdin.

Exact commands (as run, with the two environment variables the app needs):
```sh
RIG=/tmp/visua-028-rig
url=$(bash scripts/remote-rig.sh up "$RIG")
export LLL_AUTO_UPDATE=0; unset LLL_URL LLL_TOKEN LLL_TEAM LLL_WEB_URL LLL_AGENT
cd "$RIG/cwd"
# nine more teams + seed (15 issues per team across states, one comment each)
for n in 1 2 3 4 5 6 7 8 9; do LLL_CONFIG_HOME="$RIG/admin" lll team create "T0$n" -n "Load 0$n" --json >/dev/null; done
# (seed loop: 15 issues per team, states backlog/todo/in-progress/in-review/done, a comment on one each)
mkdir -p "$RIG/viewer" "$RIG/visua"
LLL_CONFIG_HOME="$RIG/viewer" lll --json-errors login --url "$url" --token - < "$RIG/token"
LLL_CONFIG_HOME="$RIG/viewer" lll team list --json | jq -r '.items | length'   # expect 10
cd /Users/dan/projects/learn/visua-lll
scripts/bundle.sh
env LLL_CONFIG_HOME="$RIG/viewer" VISUA_LLL_CONFIG_HOME="$RIG/visua" LLL_AUTO_UPDATE=0 \
  dist/VisuaLLL.app/Contents/MacOS/VisuaLLL >"$RIG/app.log" 2>&1 &
```
Note: `lll team list` for the viewer had to run with the rig as the working directory; from the repo, the repo's `.lll.toml` points this command at 127.0.0.1:8090 and overrides the home config. The app itself runs commands with the home directory as working directory, so it never sees the repo's `.lll.toml`. Shutdown: `kids=$(pgrep -P "$APP"); kill "$APP"; sleep 2; kill $kids; pkill -f '[w]atch --json --activity --team (RIG|T0[1-9])'; pkill caffeinate; bash scripts/remote-rig.sh down "$RIG"`. `pkill lll` was never used: Dan's real server (lll new … --key VIS) and the orchestrator's watch are on this Mac.

## Method
`ps` one sample every 10 s for the app and its children (`pgrep -P`), one line per sample: `epoch children total_rss_kb total_cpu app_rss_kb app_cpu`. `%cpu` on macOS is a decaying average over about the last minute (constant over time in `ps`), which suits 10 s sampling; `rss` is in KB. Median and max of a column: `awk '{print $3}' idle.txt | sort -n | awk '{a[NR]=$1} END {printf "median %s max %s\n", a[int((NR+1)/2)], a[NR]}'`.

The sampler and the activity script, verbatim (activity.sh carries one extra line the brief did not include: `unset LLL_URL LLL_TOKEN LLL_TEAM LLL_WEB_URL LLL_AGENT`, a safety addition so the activity run never inherits the outer shell's credentials):
```sh
# $RIG/sample.sh APP OUTFILE SECONDS  ->  lines: epoch children total_rss_kb total_cpu app_rss_kb app_cpu
app=$1; out=$2; end=$(( $(date +%s) + $3 ))
while [ "$(date +%s)" -lt "$end" ]; do
  pids="$app $(pgrep -P "$app" | tr '\n' ' ')"
  ps -o pid=,rss=,%cpu= -p "$(echo $pids | tr ' ' ',')" | awk -v app="$app" -v t="$(date +%s)" \
    '{rss+=$2; cpu+=$3; n++} $1==app {arss=$2; acpu=$3} END {printf "%s %d %d %.1f %d %.1f\n", t, n-1, rss, cpu, arss, acpu}' >> "$out"
  sleep 10
done
```
```sh
# $RIG/activity.sh SECONDS
export LLL_CONFIG_HOME=/tmp/visua-028-rig/admin LLL_AUTO_UPDATE=0; cd /tmp/visua-028-rig/cwd
unset LLL_URL LLL_TOKEN LLL_TEAM LLL_WEB_URL LLL_AGENT
teams=(RIG T01 T02 T03 T04 T05 T06 T07 T08 T09); i=0; end=$(( $(date +%s) + $1 ))
while [ "$(date +%s)" -lt "$end" ]; do
  t=${teams[$((i % 10))]}
  key=$(lll issue create "Load $i" -b "activity run" --team "$t" --json | jq -r .key)
  lll issue comment "$key" "ping $i" --team "$t" >/dev/null
  lll issue update "$key" --team "$t" --state in-progress >/dev/null
  i=$((i + 1)); sleep 30
done
```
Phases: 2 min warm-up (not recorded) with `caffeinate -dims &` (killed before measurement), an idle phase (`bash sample.sh $APP $RIG/idle.txt 300`), then a light-activity phase (`bash sample.sh $APP $RIG/active.txt 300` alongside `bash activity.sh 300`). 30 samples per phase, one line of output each. The idle phase is the number the plan cares about. What was not measured: the server (docker container, lll inside it) and Docker Desktop; only the Mac-side process tree was sampled. Both phases were run back to back after a clean warm-up; nothing touched the app during the phases.
