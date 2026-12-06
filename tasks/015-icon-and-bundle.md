# 015: app icon candidates and the VisuaLLL.app bundle

Status: accepted · lll issues VIS-20 (icon) and VIS-17 (bundle) · review notes at the bottom

## Goal
`scripts/bundle.sh` produces `dist/VisuaLLL.app`: a real macOS app with a name and an icon, so it shows as "visua-lll" in the Dock and Cmd-Tab and can live in /Applications. Three icon candidates are rendered for Dan to choose from; the bundle uses candidate A until he picks.

## Context the worker needs
- Model to copy: `~/projects/vibe/core-utils/mb-env/desktop/Tools/MakeIcon.swift` (28 lines: draws the icon in code) and `~/projects/vibe/core-utils/mb-env/desktop/build.sh` (bundle layout, Info.plist, ad-hoc codesign). You may READ those two files (an exception to "only read inside this directory").
- `docs/DESIGN.md` palette; lll issue VIS-20 (`lll issue view VIS-20 --team VIS`) for the icon brief and its correction comment.

## Priorities (in order)
1. The bundle launches as a regular app named visua-lll with an icon; the gate's checks pass.
2. Icons: three distinct candidates, recognisable at 16 px, clearly different from Workbench's blue tile with stacked squares (do NOT use `square.stack.3d.up.fill`).
3. Scripts are short and plain, like mb-env's.

## Latitude
The three icon designs (within: dark tile in the app's palette with a mint glyph, or a mint tile with a dark glyph; glyph ideas: `rectangle.split.3x1.fill` board columns, `checklist`, three hand-drawn vertical strokes for "lll"), bundle identifier (use `local.visua-lll`), script structure.

## APIs to use
AppKit drawing in a standalone Swift script run with `swift Tools/MakeIcon.swift DIR [A|B|C]`: `NSImage(size:flipped:drawingHandler:)` or `NSBitmapImageRep` + `NSGraphicsContext`, `NSBezierPath(roundedRect:xRadius:yRadius:)`, `NSGradient`, `NSImage(systemSymbolName:accessibilityDescription:)` with `NSImage.SymbolConfiguration(paletteColors:)`; `iconutil -c icns`; `swift build -c release`; `codesign --force --sign -`.

## Acceptance (mechanical)
```sh
set -e
scripts/bundle.sh >/dev/null
app=dist/VisuaLLL.app
test -x "$app/Contents/MacOS/VisuaLLL" || { echo "no executable in the bundle"; exit 1; }
test -s "$app/Contents/Resources/VisuaLLL.icns" || { echo "no icon in the bundle"; exit 1; }
plutil -lint "$app/Contents/Info.plist" >/dev/null
[ "$(plutil -extract CFBundleName raw "$app/Contents/Info.plist")" = "visua-lll" ] || { echo "CFBundleName must be visua-lll"; exit 1; }
[ "$(plutil -extract CFBundleIconFile raw "$app/Contents/Info.plist")" = "VisuaLLL" ] || { echo "CFBundleIconFile must be VisuaLLL"; exit 1; }
if plutil -extract LSUIElement raw "$app/Contents/Info.plist" >/dev/null 2>&1; then echo "LSUIElement must not be set (the app must show in Cmd-Tab)"; exit 1; fi
codesign --verify "$app"
for c in A B C; do test -s "dist/icon-candidates/$c.png" || { echo "missing candidate $c"; exit 1; }; done
[ "$(md5 -q dist/icon-candidates/*.png | sort -u | wc -l | tr -d ' ')" = 3 ] || { echo "candidates are not distinct"; exit 1; }
if grep -n 'square.stack.3d.up.fill' Tools/MakeIcon.swift; then echo "that glyph is Workbench's"; exit 1; fi
# the bundled app runs and photographs itself
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
rm -f .runs/015-app.png; mkdir -p .runs
"$app/Contents/MacOS/VisuaLLL" --snapshot "$PWD/.runs/015-app.png" --snapshot-after 6 & ap=$!
( sleep 25; kill $ap 2>/dev/null ) & killer=$!
wait $ap || { echo "bundled app snapshot did not exit 0"; exit 1; }
kill $killer 2>/dev/null || true
test "$(stat -f %z .runs/015-app.png)" -gt 30000
protected="Package.swift fixtures Tests Sources/LLLCore Sources/LLLClient tasks/PROTOCOL.md docs"
if ! git diff --quiet task-015-base HEAD -- $protected; then echo "protected files changed since task-015-base"; exit 1; fi
grep -q '^dist/' .gitignore || { echo "dist/ must be in .gitignore"; exit 1; }
echo GATE-015-PASSED
```
For Dan: `open dist/icon-candidates/` to pick A, B or C (tell the orchestrator); `open dist/VisuaLLL.app`, then Cmd-Tab.

## Worker prompt (paste into opencode2)

```text
You are implementing task 015 of visua-lll: three app icon candidates and a script that builds dist/VisuaLLL.app. Follow tasks/PROTOCOL.md. Your lll issues are VIS-20 (icon) and VIS-17 (bundle); claim both.

Read: tasks/015-icon-and-bundle.md; ~/projects/vibe/core-utils/mb-env/desktop/Tools/MakeIcon.swift and ~/projects/vibe/core-utils/mb-env/desktop/build.sh (you may read these two outside files; copy their approach); docs/DESIGN.md (palette); `lll issue view VIS-20 --team VIS` (the icon brief and its correction).

What matters most: 1) the bundle launches as a regular app named visua-lll with an icon, and the gate passes; 2) three distinct icon candidates, readable at 16 px, unlike Workbench's (never the glyph square.stack.3d.up.fill); 3) short plain scripts.

Do:
- Tools/MakeIcon.swift: a standalone script, run as `swift Tools/MakeIcon.swift OUTDIR CANDIDATE` (CANDIDATE is A, B or C). It writes OUTDIR/VisuaLLL.iconset/ with icon_16x16.png … icon_512x512@2x.png (sizes 16, 32, 128, 256, 512 at 1x and 2x) and OUTDIR/CANDIDATE.png at 512 px. Same tile geometry as mb-env (892 of 1024, radius 198, soft shadow, thin light edge). Three designs of your choice within the task file's Latitude. Colours from DESIGN.md's palette (canvas 0.075/0.086/0.105, accent 0.47/0.84/0.73).
- scripts/bundle.sh: `swift build -c release`; render all three candidates into dist/icon-candidates/ (A.png, B.png, C.png); build the iconset for the chosen candidate (read it from the file `Tools/icon-choice` if present, default A) and run `iconutil -c icns` to make VisuaLLL.icns; assemble dist/VisuaLLL.app (Contents/MacOS/VisuaLLL, Contents/Resources/VisuaLLL.icns, Contents/Info.plist with CFBundleName visua-lll, CFBundleDisplayName visua-lll, CFBundleExecutable VisuaLLL, CFBundleIdentifier local.visua-lll, CFBundleIconFile VisuaLLL, CFBundlePackageType APPL, CFBundleShortVersionString 0.1.0, LSMinimumSystemVersion 14.0, NSHighResolutionCapable true; no LSUIElement); `codesign --force --sign - dist/VisuaLLL.app`. Print the app path at the end.
- Add `dist/` to .gitignore.
- A one-paragraph "Build the app" section in README.md: `scripts/bundle.sh`, then `open dist/VisuaLLL.app` or copy it to /Applications.

You cannot see the icons. Check what you can: sizes with `sips -g pixelWidth`, that the three PNGs differ (`md5 -q`), and that a 16 px render is not blank (`sips -z 1 1 … ; xxd`). Say in your final list that the look needs Dan's eyes.

Steps: 1) NOTES.md plan, claim both issues. 2) MakeIcon.swift; render the three; commit. 3) bundle.sh + .gitignore + README; run it; commit. 4) `scripts/gate.sh 015` → GATE-015-PASSED; finish per PROTOCOL.md for VIS-20 and VIS-17.

Not in this task: notarization, a DMG, auto-launch at login, Sparkle updates.
```

## Review notes (director)
- 2026-12-05 (orchestrator): accepted, first run, via the queue. Gate rerun passed. Candidates: A mint board columns on a dark tile, B checklist, C three rounded mint strokes (lll). Bundle uses A until Dan picks.
