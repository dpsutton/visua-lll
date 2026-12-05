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

## What the director checks in review

- Acceptance commands pass when the director reruns them.
- No logic in the app target that belongs in `LLLCore`; no direct server calls; no WebKit.
- Fixtures and existing tests unchanged unless the task says otherwise.
- NOTES.md records any decision the worker made on its own.
