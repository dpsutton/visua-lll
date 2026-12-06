# 028: resource measurement with 10 live boards; README for Bryan

Status: todo · lll issue VIS-18 · review notes at the bottom

## Goal
Two documents exist that did not before: `docs/RESOURCES.md` with measured idle CPU and resident memory of visua-lll (the app plus its ten `lll watch` children) over about ten minutes with ten live boards, and a short README section telling Bryan (lll's author) what visua-lll is and how to run it. No code changes.

## Context the worker needs
- `docs/PLAN.md` lines 11, 26 and 50 (the budget: "idle CPU ≈ 0", "well under ~80 MB", the fallback if ten children are too heavy); `docs/ARCHITECTURE.md` "Ten boards" paragraph and the Resources row of its test table.
- `docs/DECISIONS.md` D2, D12, D14: the app addresses a board by URL + team key; it reads server URLs from the lll config directory, which `LLL_CONFIG_HOME` relocates (`LLLConfigFiles.directory` in `Sources/LLLCore/Invocation.swift`); `VISUA_LLL_CONFIG_HOME` relocates the app's own state (`Sources/LLLClient/AppConfigStore.swift`). Both variables are inherited by every `lll` the app spawns (`LLLCommandBuilder.make` strips only `LLL_URL/TOKEN/TEAM/WEB_URL/SORT/AGENT`).
- `scripts/remote-rig.sh` (read it; do not change it): a throwaway lll 1.9.0 server in docker on a random loopback port, with a read-write member and a token in `DIR/token`. Verified today: that member can `lll team create`, and `lll login --url URL --token -` into a fresh `LLL_CONFIG_HOME` writes `<home>/lll/lll.toml` with the url, which is exactly the file the app's discovery reads.
- `scripts/bundle.sh` builds the release app into `dist/VisuaLLL.app`.

## Setup: one docker rig, ten teams (follow this; the reasons are for RESOURCES.md)
What is measured is the Mac-side process tree: the app and its ten `lll watch` children (plus the short-lived one-shot `lll` commands they trigger). The server is not measured and does not need to be on this Mac, so ten boards = ten teams on one server. One server, one container, one `down`.

Why the docker rig and not `lll up` / `lll new` on this machine: `lll new` writes `~/.config/lll/boards/<key>` and a login beside Dan's real config, and `lll up` without a configured team asks on stdin; both would run next to the real VIS server on 127.0.0.1:8090/8100. The rig maps a random port (`-p 127.0.0.1:0:8100`), keeps its data and its logins under one directory, and `remote-rig.sh down` removes the container and the directory. Nothing in this task reads or writes `~/.config/lll` or talks to 8090/8100.

```sh
RIG=/tmp/visua-028-rig                      # fixed path: the Acceptance block checks it is gone afterwards
url=$(bash scripts/remote-rig.sh up "$RIG")  # prints http://127.0.0.1:<random port>
export LLL_AUTO_UPDATE=0; unset LLL_URL LLL_TOKEN LLL_TEAM LLL_WEB_URL LLL_AGENT
cd "$RIG/cwd"
# 1. nine more teams (RIG exists already): the rig's read-write member creates them
for n in 1 2 3 4 5 6 7 8 9; do LLL_CONFIG_HOME="$RIG/admin" lll team create "T0$n" -n "Load 0$n" --json >/dev/null; done
# 2. seed: about 15 issues per team across states, so the boards look real (a loop over
#    `lll issue create "Seed N" --state S -p P --team T --json`; one comment on a few of them)
# 3. the app's own lll login, in a config home of its own (token on stdin; never echo it)
mkdir -p "$RIG/viewer" "$RIG/visua"
LLL_CONFIG_HOME="$RIG/viewer" lll --json-errors login --url "$url" --token - < "$RIG/token"
LLL_CONFIG_HOME="$RIG/viewer" lll team list --json | jq -r '.items | length'   # expect 10
cd /Users/dan/projects/learn/visua-lll
```

Launch the release app with the two variables, by running the bundle's binary directly (so the environment reaches it; `open` would not pass it):
```sh
scripts/bundle.sh
env LLL_CONFIG_HOME="$RIG/viewer" VISUA_LLL_CONFIG_HOME="$RIG/visua" LLL_AUTO_UPDATE=0 \
  dist/VisuaLLL.app/Contents/MacOS/VisuaLLL >"$RIG/app.log" 2>&1 &
APP=$!
sleep 30; pgrep -P "$APP" -fl | grep -c 'watch --json --activity'   # expect 10
```
The sidebar should show ten boards (RIG, Load 01 … Load 09), all live. If it shows Dan's VIS boards, stop: the environment did not reach the app.

## Measurement
Sample the app and its current children every 10 s with `ps`; one line per sample. Keep the sampler and the activity script under `$RIG/` (they go away with the rig) and paste both into RESOURCES.md's Method section so the run can be repeated.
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
`rss` is in KB; `%cpu` on macOS is a decaying average over about the last minute, which suits 10 s sampling. Median and max of a column: `awk '{print $3}' idle.txt | sort -n | awk '{a[NR]=$1} END {printf "median %s max %s\n", a[int((NR+1)/2)], a[NR]}'`.

Phases, after a 2-minute warm-up that is not recorded (`caffeinate -dims &` for the duration so the Mac does not sleep; kill it afterwards):
1. **Idle, 5 min**: app window open, nothing touched, no writes to the server. `bash $RIG/sample.sh $APP $RIG/idle.txt 300`.
2. **Light activity, 5 min**: the activity script below runs alongside the sampler (`bash $RIG/sample.sh $APP $RIG/active.txt 300`). Every ~30 s it creates an issue in the next team round-robin, comments on it and moves it to in-progress, as the rig's read-write member:
```sh
# $RIG/activity.sh SECONDS
export LLL_CONFIG_HOME=/tmp/visua-028-rig/admin LLL_AUTO_UPDATE=0; cd /tmp/visua-028-rig/cwd
teams=(RIG T01 T02 T03 T04 T05 T06 T07 T08 T09); i=0; end=$(( $(date +%s) + $1 ))
while [ "$(date +%s)" -lt "$end" ]; do
  t=${teams[$((i % 10))]}
  key=$(lll issue create "Load $i" -b "activity run" --team "$t" --json | jq -r .key)
  lll issue comment "$key" "ping $i" --team "$t" >/dev/null
  lll issue update "$key" --team "$t" --state in-progress >/dev/null
  i=$((i + 1)); sleep 30
done
```
Optional cross-check if time allows: `ps -o cputime= -p PID` for the app and each watch child at the start and end of the idle phase; the delta in seconds divided by 300 is the true average CPU fraction for that phase.

Report per phase: median and max of total RSS (app + children, in MB = KB/1024), of total %CPU, and of the app alone; plus the number of children seen (median) and how many one-shot `lll` commands you noticed (children count above 10). The idle phase is the number the plan cares about.

## Shutdown and cleanup (always, even if the run went wrong)
```sh
kids=$(pgrep -P "$APP"); kill "$APP"; sleep 2; kill $kids 2>/dev/null   # children are re-parented when the app dies, so kill them by the list taken before
pkill -f '[w]atch --json --activity --team (RIG|T0[1-9])' 2>/dev/null; pkill caffeinate   # [w] so the pattern never matches its own shell
bash scripts/remote-rig.sh down /tmp/visua-028-rig
```
Do not `pkill lll`: Dan's real server (`lll new … --key VIS`) and the orchestrator's `lll watch … --team VIS` are running on this Mac.

## docs/RESOURCES.md (new file; the Acceptance block greps for the marked lines)
```
# Resources
Measured: <date>, macOS <version>, <chip>, lll <version>, visua-lll <git short sha>, release build
- Boards: 10 (one docker lll server, 10 teams), watch children: 10

## Numbers
| Phase | Total RSS MB median | Total RSS MB max | Total CPU % median | Total CPU % max | App RSS MB median | App CPU % median |
|---|---|---|---|---|---|---|
| Idle (5 min) | … | … | … | … | … | … |
| Activity (5 min, one write every ~30 s) | … | … | … | … | … | … |

Per watch child: about … MB RSS, … % CPU idle (total minus app, divided by 10).

## Verdict
Against docs/PLAN.md (idle CPU ≈ 0; memory "well under ~80 MB" was written for one child): two or three sentences, and whether the fallback in ARCHITECTURE.md ("watch only recently active boards") looks necessary. Report, do not decide.

## Setup
Why one docker rig with ten teams (the reasons from this brief, in your words), the exact commands.

## Method
The sampler and activity scripts verbatim, the phases, what `%cpu` means on macOS, what was not measured (the server, Docker Desktop).
```
Units with the number: `12.3 MB`, `0.4 %`. Length is approximate; do not pad.

## README section (edit README.md; append at the end)
Heading exactly `## What visua-lll is (for Bryan)`. Up to about 15 lines: what the app is (a native macOS viewer of lll boards that runs `lll … --json` and one `lll watch --json --activity` per board, never the server API; read-only; one sidebar of many boards, findable with Cmd-Tab), what it needs (macOS 14+, `lll` 1.9.0 on PATH, a login in `~/.config/lll`), how to build and run it (`scripts/bundle.sh`, `open dist/VisuaLLL.app`; a folder with `.lll.toml` or a pasted token adds a board), and one line pointing at `docs/RESOURCES.md` for what it costs. Tone: a note to a colleague, no marketing.

## Acceptance (mechanical)
```sh
set -e
test -f docs/RESOURCES.md || { echo "missing docs/RESOURCES.md"; exit 1; }
grep -Eq '^- Boards: 10' docs/RESOURCES.md || { echo "RESOURCES.md must state Boards: 10"; exit 1; }
grep -Eq '^\| *Idle' docs/RESOURCES.md || { echo "no Idle row"; exit 1; }
grep -Eq '^\| *Activity' docs/RESOURCES.md || { echo "no Activity row"; exit 1; }
[ "$(grep -Eo '[0-9]+(\.[0-9]+)? MB' docs/RESOURCES.md | wc -l)" -ge 4 ] || { echo "expected memory numbers with MB"; exit 1; }
[ "$(grep -Eo '[0-9]+(\.[0-9]+)? ?%' docs/RESOURCES.md | wc -l)" -ge 4 ] || { echo "expected CPU numbers with %"; exit 1; }
grep -q '^## Method' docs/RESOURCES.md || { echo "no Method section"; exit 1; }
grep -q '^## Verdict' docs/RESOURCES.md || { echo "no Verdict section"; exit 1; }
grep -q 'sample.sh' docs/RESOURCES.md || { echo "Method must include the sampler"; exit 1; }
grep -q '^## What visua-lll is (for Bryan)' README.md || { echo "README section for Bryan missing"; exit 1; }
[ -z "$(git status --porcelain -- docs/RESOURCES.md README.md)" ] || { echo "commit RESOURCES.md and README.md"; exit 1; }
protected="Package.swift fixtures Tests Sources scripts tasks/PROTOCOL.md docs/ARCHITECTURE.md docs/DECISIONS.md docs/DESIGN.md docs/PLAN.md docs/ROADMAP.md"
if ! git diff --quiet task-028-base HEAD -- $protected; then echo "protected files changed (this task writes docs only)"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
# everything cleaned up: no rig container, no rig directory, no rig watchers, no extra lll listeners
[ -z "$(docker ps -aq --filter name=visua-rig 2>/dev/null)" ] || { echo "rig container still exists"; exit 1; }
test ! -e /tmp/visua-028-rig || { echo "/tmp/visua-028-rig still exists"; exit 1; }
if pgrep -f '[w]atch --json --activity --team (RIG|T0[1-9])' >/dev/null; then echo "rig watch children still running"; exit 1; fi
[ "$(lsof -nP -iTCP -sTCP:LISTEN -a -c lll -F n 2>/dev/null | grep '^n' | grep -vcE ':(8090|8100)$')" -eq 0 ] || { echo "an lll server other than Dan's is listening"; exit 1; }
swift build 2>&1 | tail -1
echo GATE-028-PASSED
```
For Dan: read the Verdict; if the idle numbers are not ≈ 0 % and comfortably small, that is the moment to decide on the ARCHITECTURE.md fallback.

## Worker prompt
```text
You are doing task 028 of visua-lll: measure what the app costs with ten live boards and write it down; plus a README section for lll's author. Follow tasks/PROTOCOL.md (your issue VIS-18 is already claimed and started for you). No Swift changes in this task.

Read tasks/028-resource-measurement.md fully (setup, measurement, cleanup, the RESOURCES.md outline, the README section, Acceptance), then scripts/remote-rig.sh, docs/PLAN.md lines 11, 26, 50 and the "Ten boards" paragraph of docs/ARCHITECTURE.md.

Safety first, in this order: 1) never read, write or back up ~/.config/lll; never use ports 8090 or 8100; never `pkill lll`; every lll command in this task carries LLL_CONFIG_HOME=/tmp/visua-028-rig/admin or /tmp/visua-028-rig/viewer, and the app runs with both LLL_CONFIG_HOME and VISUA_LLL_CONFIG_HOME set as the brief shows. 2) Numbers are honest: paste what the sampler printed; if a phase was disturbed (you touched the app, the Mac slept, a sample failed) say so or rerun it. 3) Cleanup always runs, even after a failure. 4) Then the prose.

Steps: 1) NOTES.md plan (about 15 lines), first command within a minute. 2) Rig up, nine teams, seed, viewer login, `team list` shows 10. 3) scripts/bundle.sh; launch the binary with the environment; confirm 10 watch children with pgrep. 4) Warm-up 2 min, idle 5 min sampled, activity 5 min sampled (activity.sh alongside). 5) Shutdown and `remote-rig.sh down`; confirm with the Acceptance's cleanup lines. 6) Write docs/RESOURCES.md and the README section; commit both by path. 7) scripts/gate.sh 028 -> GATE-028-PASSED; finish per PROTOCOL.md.

Latitude: seed shape, exact wording and length (numbers in the brief are approximate), the order of the Setup and Method prose. Not yours: the heading texts and table columns the Acceptance block greps, the fixed /tmp/visua-028-rig path, the phase lengths (about 5 + 5 min). Any claim about the environment (ports in use, docker image present, lll version) is checked with a command and marked verified in NOTES.md. If the rig fails to come up or the sidebar shows VIS boards instead of the ten Load boards, stop, run the cleanup, and ask @director with the exact output.
```

## Review notes (director)
- (planner, 2026-12-05) Rig behaviour verified by hand before writing this brief: `remote-rig.sh up` on a random port, the member's `team create`, `login --url --token -` into a fresh config home (writes `<home>/lll/lll.toml`), `down` removing container and directory; the sampler one-liner and the lsof filter run as written on this Mac.
