# visua-lll

A light native macOS viewer for [lll](https://github.com/escherize/lll) boards: a workbench-style sidebar of many boards, live via `lll watch`, findable with Cmd-Tab. The lll CLI is the product; this app is a thin, read-only client.

## Build the app

`scripts/bundle.sh` builds `dist/VisuaLLL.app`: it compiles the release binary, renders the three icon candidates into `dist/icon-candidates/` (A, B, C), builds the iconset for the chosen candidate (`Tools/icon-choice`), and assembles the app with ad-hoc codesigning. Then `open dist/VisuaLLL.app`, or copy it to /Applications.

## How it is built

By agents working through this repo's own lll board (team VIS): a builder and a planner/reviewer, independent, no coordinator. See `CLAUDE.md` and `HANDOFF.md`.

Plan: `docs/PLAN.md`. lll reference: `reference/` (lll 1.9.0).
