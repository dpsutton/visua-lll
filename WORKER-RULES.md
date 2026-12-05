# Rules for worker prompts (and for workers)

Learned on 2026-12-05 running DeepSeek, Qwen4, Flash-Next and Inkling on real tasks. The director includes the relevant lines in every task prompt.

## What workers need to hear

- **What matters most, in order.** Workers satisfy every instruction literally and can't rank them on their own.
- **Explicit latitude ("explicitly vague").** Say where they decide: "visual design is your call", "length is approximate". Unstated latitude is read as a hard requirement.
- **Soft bounds, not exact numbers:** "up to about N lines; going over is fine if the content needs it; don't trim or pad to hit a number."
- **Think on disk, not in your head.** Write NOTES.md first (≲ 15 lines: plan + what you're unsure of), update it as you learn; it survives interruptions, hidden thinking doesn't.
- **Small visible steps:** each ends in `swift build` / `swift test` / a fixture diff; commit after each green step.
- **Let the compiler and tests decide:** when a detail can be settled by compiling or a quick test, do that instead of deliberating.
- **Don't change the toolchain.** If something seems broken in Swift/SwiftPM/Xcode, stop and show a minimal reproduction.
- **Name the APIs** you expect (e.g. `Process` + `Pipe` + `FileHandle.bytes.lines`, `MenuBarExtra`, `NSApplication.setActivationPolicy(.regular)`, `JSONDecoder` with `.convertFromSnakeCase` where appropriate). One named API saves an hour of spiralling.
- **Only read files inside this directory** (the reference docs are in `reference/`, fixtures in `fixtures/`).
- **Definition of done** = the task's acceptance commands, run and shown.

## Inkling-specific (observed 2026-12-05; put the relevant lines in every task prompt)

- **It deliberates silently before acting** (up to ~30k tokens before a first commit). Prompt: "Your first action, within a minute: write NOTES.md (≲ 15 lines), then the first file. If you notice you've been reasoning for a while without a tool call, stop, write your current thinking into NOTES.md, and run something."
- **It states facts confidently that it hasn't checked** (e.g. "unix sockets can't cross ssh"; "these logs have no parallel slots" when a sample did). Prompt: "Any claim about the data, fixtures, or environment must be checked with a command or a file read; in NOTES.md mark each such claim *verified (how)* or *assumed*." Director: spot-check the assumed ones.
- **It knows older APIs better than newer ones**, and when it doesn't know the right API it builds heavy machinery (it hijacked a TCP connection instead of using Go's `http.ResponseController`). Prompt: **name the APIs and minimum versions**, and say "prefer the simplest standard-library approach; no third-party packages; no AppKit unless the task names it."
  - For this project, likely names: `MenuBarExtra` (macOS 13), `NavigationSplitView` (13), `@Observable` / Observation (14), `Process` + `Pipe` + `FileHandle.bytes.lines` (async line reading), `AsyncStream`, `Task` cancellation, `NSApplication.shared.setActivationPolicy(.regular)`, `JSONDecoder` (with `CodingKeys`, unknown fields ignored).
- **Swift 6 strict concurrency is a likely spiral.** Decide it for the worker: fix `swift-tools-version` and the Swift language mode in the package skeleton task (e.g. language mode 5 for the app target at first, or `@MainActor` on the view model and `Sendable` value types in `LLLCore`), and tell it: "if a concurrency diagnostic takes more than two attempts, stop and paste it into NOTES.md for review."
- **It runs ahead.** Prompt: "Do only this task. Put follow-ups and ideas in NOTES.md under *Later*; don't implement them."
- **It takes numbers literally** (trimmed a plan to exactly 150 lines). Use soft bounds and say "don't trim or pad to hit a number."
- **It may "fix" inputs to make tests pass.** Prompt: "Never edit fixtures or acceptance tests; if they look wrong, stop and explain with the exact mismatch." Decode only fields the contract names; ignore unknown fields; never invent fields.
- **It can't see the UI.** For view tasks, the acceptance includes a short checklist of what *Dan* should look at (layout, Cmd-Tab, Dock badge), and the worker should end by listing what it couldn't verify.
- **Hosted specifics:** Tinker's OpenAI-compatible endpoint accepts `reasoning_effort`; for purely mechanical tasks a lower effort may cut the silent deliberation (worth trying via opencode's model options if available). A transient "billing status" error has been seen once; retrying worked.

## What the director checks in review

- Acceptance commands pass when the director reruns them.
- No logic in the app target that belongs in `LLLCore`; no direct server calls; no WebKit.
- Fixtures and existing tests unchanged unless the task says otherwise.
- NOTES.md records any decision the worker made on its own.
