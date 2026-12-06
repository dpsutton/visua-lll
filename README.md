# visua-lll

A light native macOS viewer for [lll](https://github.com/escherize/lll) boards: a workbench-style sidebar of many projects, live via `lll watch`, findable with Cmd-Tab. The lll CLI is the product; this app is a thin client.

## How this repo is run

- **Director:** Fable (or Claude) reads `CLAUDE.md`, writes `docs/ARCHITECTURE.md`, `docs/DECISIONS.md`, fixtures, and task briefs in `tasks/`, and reviews each result.
- **Worker:** Inkling 2 Mini hosted on Tinker, via `opencode2` in this directory (`opencode.json`; key read from `~/.config/tml/api_key`). One task at a time; rules in `WORKER-RULES.md`.

Start the director:
```sh
cd ~/projects/learn/visua-lll && claude --model claude-fable-5-1
# then: "Read CLAUDE.md and start with step 1."
```

Run a worker task:
```sh
cd ~/projects/learn/visua-lll && opencode2
# paste the "Worker prompt" from tasks/NNN-*.md
```

Plan: `docs/PLAN.md` (copy of ~/projects/work/plans/visua-lll.md). lll reference: `reference/` (lll 1.9.0).

## Build the app

`scripts/bundle.sh` builds `dist/VisuaLLL.app`: it compiles the release binary, renders the three icon candidates into `dist/icon-candidates/` (A, B, C), builds the iconset for the chosen candidate (`Tools/icon-choice`, default A), and assembles the app with ad-hoc codesigning. Then `open dist/VisuaLLL.app` — or copy it to /Applications. To pick a different icon, write the candidate letter into `Tools/icon-choice` (e.g. `B`) and re-run `scripts/bundle.sh`.
