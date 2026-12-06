# visua-lll

A light native macOS viewer for [lll](https://github.com/escherize/lll) boards: a workbench-style sidebar of many boards, live via `lll watch`, findable with Cmd-Tab. The lll CLI is the product; this app is a thin, read-only client.

## Build the app

`scripts/bundle.sh` builds `dist/VisuaLLL.app`: it compiles the release binary, renders the three icon candidates into `dist/icon-candidates/` (A, B, C), builds the iconset for the chosen candidate (`Tools/icon-choice`), and assembles the app with ad-hoc codesigning. Then `open dist/VisuaLLL.app`, or copy it to /Applications.

## How it is built

By agents working through this repo's own lll board (team VIS): a builder and a planner/reviewer, independent, no coordinator. See `CLAUDE.md` and `HANDOFF.md`.

Plan: `docs/PLAN.md`. lll reference: `reference/` (lll 1.9.0).

## What visua-lll is (for Bryan)

A native macOS viewer for lll boards: one workbench-style sidebar of many boards, each live via its own `lll watch --json --activity` child, findable with Cmd-Tab like any Dock app. It runs `lll … --json` and never talks to the server API directly; it is read-only and never writes to lll.

What it needs: macOS 14+, `lll` 1.9.0 on PATH, and a login in `~/.config/lll` (a remote server is added with its URL and a pasted token).

How to build and run it: `scripts/bundle.sh` builds `dist/VisuaLLL.app`, then `open dist/VisuaLLL.app`. A folder with a `.lll.toml` or a pasted server token adds a board through the welcome screen.

What it costs: ten boards about 249 MB RSS and 0.0 % CPU idle on the Mac — see `docs/RESOURCES.md`.
