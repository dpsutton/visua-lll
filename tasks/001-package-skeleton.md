# 001: package skeleton

Status: accepted · lll issue VIS-4 · review notes at the bottom

## Goal
A SwiftPM package with the three targets from `docs/ARCHITECTURE.md`, two test targets with one passing test each, and an app that launches a window and shows up in the Dock and Cmd-Tab. No lll logic yet.

## Context the worker needs
- `docs/ARCHITECTURE.md`, section "Modules" only.
- `docs/DECISIONS.md`, D9.

## Priorities (in order)
1. `swift build` and `swift test` pass with the exact `Package.swift` below.
2. The app launches a regular window (Dock icon, Cmd-Tab entry) when run from the terminal.
3. Small and plain: placeholders only, nothing from later tasks.

## Latitude
Placeholder wording, file names inside each target, and the placeholder window's look.

## APIs to use
- Swift Testing: `import Testing`, `@Test`, `#expect` (not XCTest).
- SwiftUI `App`, `WindowGroup`, `NavigationSplitView` (macOS 13+).
- `@NSApplicationDelegateAdaptor` with an `NSApplicationDelegate` whose `applicationDidFinishLaunching` calls `NSApp.setActivationPolicy(.regular)` and `NSApp.activate(ignoringOtherApps: true)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -3
swift test 2>&1 | tail -5
grep -q 'swiftLanguageModes: \[.v5\]' Package.swift
grep -q 'swift-tools-version: 6.0' Package.swift
! grep -rn 'import WebKit' Sources
! grep -rnE 'import (SwiftUI|AppKit)' Sources/LLLCore Sources/LLLClient
test "$(git status --porcelain -- docs reference tasks fixtures CLAUDE.md WORKER-RULES.md | wc -l)" -eq 0 || echo "note: director files have uncommitted changes (fine if the director made them)"
.build/debug/VisuaLLL & pid=$!; sleep 4; kill -0 $pid; kill $pid
echo GATE-001-PASSED
```
For Dan to look at: run `swift run VisuaLLL`; a window titled "visua-lll" appears, there is a Dock icon, and Cmd-Tab lists it.

## Worker prompt (paste into opencode2)

```text
You are implementing task 001 of visua-lll, a native macOS viewer for lll boards. This task is only the Swift package skeleton. Work in the current directory.

Read first (only these): tasks/001-package-skeleton.md, docs/ARCHITECTURE.md section "Modules", docs/DECISIONS.md entry D9. Only read files inside this directory.

Your first action, within a minute: create NOTES.md with a "Task 001" section (up to about 15 lines: your plan, and anything you are unsure of). Then write Package.swift. If you notice you have been reasoning for a while without a tool call, stop, write your current thinking into NOTES.md, and run something.

What matters most, in order:
1. `swift build` and `swift test` pass using exactly this Package.swift (do not change it):

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "visua-lll",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "LLLCore"),
        .target(name: "LLLClient", dependencies: ["LLLCore"]),
        .executableTarget(name: "VisuaLLL", dependencies: ["LLLCore", "LLLClient"]),
        .testTarget(name: "LLLCoreTests", dependencies: ["LLLCore"]),
        .testTarget(name: "LLLClientTests", dependencies: ["LLLClient"]),
    ],
    swiftLanguageModes: [.v5]
)

2. The app opens a normal window and appears in the Dock and Cmd-Tab when started with `swift run VisuaLLL`.
3. Keep it small and plain. Placeholders only.

What to create:
- Sources/LLLCore: one file with `public enum LLLCoreInfo { public static let targetLLLVersion = "1.9.0" }`. LLLCore imports Foundation only.
- Sources/LLLClient: one file with a public placeholder that uses LLLCore, for example `public enum LLLClientInfo { public static let coreVersion = LLLCoreInfo.targetLLLVersion }`. Foundation only; no SwiftUI or AppKit here.
- Sources/VisuaLLL: a SwiftUI app. `@main struct VisuaLLLApp: App` with one `WindowGroup("visua-lll")` containing a `NavigationSplitView` whose sidebar is a `List` with one placeholder row ("No boards yet") and whose detail shows the text "visua-lll" and "lll \(LLLCoreInfo.targetLLLVersion)". Because the app is started from the terminal and is not bundled yet, add an `NSApplicationDelegate` class, attach it with `@NSApplicationDelegateAdaptor`, and in `applicationDidFinishLaunching` call `NSApp.setActivationPolicy(.regular)` and `NSApp.activate(ignoringOtherApps: true)`. That is the only AppKit use in this task.
- Tests/LLLCoreTests and Tests/LLLClientTests: one test each, using Swift Testing (`import Testing`, `@Test`, `#expect`), not XCTest. Each checks its placeholder value.

Your call (decide and move on): file names inside each target, placeholder wording, how the placeholder window looks.

Rules:
- Do only this task. Ideas and follow-ups go in NOTES.md under "Later"; do not implement them. No models, no JSON decoding, no process spawning, no menu bar item, no bundling script.
- Prefer the simplest standard approach. No third-party packages. No WebKit.
- The package uses Swift 5 language mode on purpose (D9). Do not change the tools version, the language mode or the platform. If the toolchain seems broken, stop and write a minimal reproduction in NOTES.md.
- If any compiler error takes more than two attempts, stop and paste the exact error into NOTES.md.
- Let the compiler decide details: build instead of deliberating.
- Any claim about the environment must be checked with a command; in NOTES.md mark each such claim "verified (how)" or "assumed".
- Do not edit anything under docs/, reference/, tasks/, fixtures/, or CLAUDE.md, WORKER-RULES.md, opencode.json.
- Commit after each green step. Stage only files you created or changed, by path (never `git add -A` or `git add .`); the director has uncommitted files in docs/ and tasks/ that are not yours to commit.

Steps (each ends with a command you run and show):
1. NOTES.md, Package.swift, the two library targets and their tests. Run `swift build` and `swift test`. Commit.
2. The app target. Run `swift build`. Then check it launches: `.build/debug/VisuaLLL & pid=$!; sleep 4; kill -0 $pid && echo RUNNING; kill $pid`. Commit.
3. Run the whole Acceptance block from tasks/001-package-skeleton.md and show its output. It must end with GATE-001-PASSED.

If you need a decision or are stuck: write the question in NOTES.md under "Questions", then post it to the director with
  . ./agent-inkling.env && lll issue comment VIS-4 "@director <your question, with the exact error or the two options you see>"
(agent-inkling.env holds your board identity, bot-inkling. Source it; never print, copy or commit it.)
Carry on with any part that does not depend on the answer; if nothing is left, stop and say you are waiting. Answers arrive as comments on VIS-4 (`. ./agent-inkling.env && lll issue comment VIS-4` lists them).
When you start, run `. ./agent-inkling.env && lll issue start VIS-4 && lll issue claim VIS-4`; when the gate passes, run `. ./agent-inkling.env && lll issue update VIS-4 --state in-review`.

Done means: the Acceptance block passes and you have shown its output. Finish with a short list of what you could not verify yourself (you cannot see the window; say so).
```

## Review notes (director)
- 2026-12-05: accepted. Gate rerun by director: GATE-001-PASSED (commits 37e9ec1, 6039ac5). Package.swift verbatim; placeholders only; AppKit only in the app delegate; NOTES.md marks verified/assumed.
- Worker took two commits and no questions; brief length was right for this size of task.
- Not verified by anyone yet: the window, Dock icon and Cmd-Tab entry (Dan: `swift run VisuaLLL`).
