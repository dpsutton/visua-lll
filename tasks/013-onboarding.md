# 013: onboarding (first run, add a board from a folder, add a remote server)

Status: accepted · lll issue VIS-21 · review notes at the bottom

## Goal
A first launch with nothing configured shows a welcome screen that says what the app found and offers the one next step that fits, instead of an empty window. From that screen (and from Boards ▸ Add Board…) a person adds a board by choosing a project folder, or adds a remote server by pasting a token; the boards then appear in the sidebar and come back on the next launch. Every connection state is explained in plain words. App state lives in one JSON file under `~/.config/visua-lll/`. The app stays read-only (D10) and never stores a token (D12, D14).

## Context the worker needs
- Stubs with `fatalError("task 013")`: `Sources/LLLCore/AppConfig.swift`, `Sources/LLLCore/Plain.swift`, three new methods in `Sources/LLLCore/Invocation.swift` (`with(configHome:)`, `configGet(key:in:)`, `login(url:)`) plus the `configHome` field that `make` must honour; `Sources/LLLClient/AppConfigStore.swift`, `FolderBoards.swift`, `ServerLogin.swift`, `LLLRunner.run(_:input:)`, and the new members of `Sources/LLLClient/Workbench.swift` (`Entry.serverID`, `config`, `store`, `addFolder`, `removeFolder`, `addServer`, `removeServer`, `hide`, `unhide`, `hidden`; `refresh()` and `sorted` grow as their doc comments say).
- Director-owned tests: `Tests/LLLCoreTests/AcceptanceOnboardingCoreTests.swift` (exact strings and builder rules), `Tests/LLLClientTests/AcceptanceOnboardingTests.swift` (store, folders, login, workbench). The fake CLI `fixtures/bin/fake-lll` has new modes; its header documents them.
- `docs/DECISIONS.md` D2, D3, D10, D12, D14; `docs/DESIGN.md`; the current views in `Sources/VisuaLLL/`.
- lll facts the worker cannot check (verified by the director against lll 1.9.0): `lll config get url` always answers (default `http://127.0.0.1:8090`), `lll config get team` exits 1 when no team is set; `lll login --url U --token -` reads the token from stdin and writes `$LLL_CONFIG_HOME/lll/lll.toml`; failures are exit 6 `not_authenticated`, 1 `network_error`, 2 `usage`, and a failed login writes nothing; a URL the default config knows no token for answers exit 6 `not_authenticated`.

## Priorities (in order)
1. The acceptance tests pass unchanged; views stay views; the token goes to `lll login` on stdin and nowhere else (never into `config.json`, a log, a label, or an argument).
2. The flows work end to end on the real CLI: folder → board appears; URL + token → boards appear; both survive a relaunch; Remove undoes them.
3. The welcome screen reads like a person wrote it: short, says what was found, one fitting next step, DESIGN.md look.

## Latitude
Layout within the structure given, symbols, file split, private names, how the add-server form shows progress, the exact wording of anything not pinned by a test.

## APIs to use
`JSONEncoder` (`.prettyPrinted`, `.sortedKeys`) and `JSONDecoder` with `decodeIfPresent`; `FileManager.default` (`createDirectory(at:withIntermediateDirectories:)`, `fileExists(atPath:isDirectory:)`, `removeItem(at:)`) in LLLClient only; `Data.write(to:options: .atomic)`; `Pipe` + `fileHandleForWriting.write(contentsOf:)` + `closeFile()` for stdin; `UUID().uuidString`; `String.trimmingCharacters(in: .whitespacesAndNewlines)`. Views: `NSOpenPanel` (`canChooseDirectories`, `canChooseFiles`, `allowsMultipleSelection`, `prompt`, `runModal()`, `url`), `TextField`, `SecureField`, `Button` + `.disabled`, `ProgressView().controlSize(.small)`, `.contextMenu`, `.keyboardShortcut("n", modifiers: .command)`, `.textSelection(.enabled)`.

## Acceptance (mechanical)
```sh
set -e
swift build 2>&1 | tail -2
for i in 1 2 3; do
  out=$(swift test 2>&1) || { echo "run $i failed"; echo "$out" | grep -E "error|recorded an issue|timed out|✘" | head -30; echo "$out" | tail -15; exit 1; }
  for s in AcceptanceOnboardingCore AcceptanceAppConfigStore AcceptanceFolderBoards AcceptanceServerLogin AcceptanceOnboardingWorkbench AcceptanceDescribe AcceptanceIssueDetail AcceptanceWorkbench AcceptanceDiscovery AcceptanceBoardClient AcceptanceBoardSession AcceptanceRunner AcceptanceWatchProcess AcceptanceWatchStatus AcceptanceDerived AcceptanceInvocation AcceptanceReducer AcceptanceDecoding; do echo "$out" | grep -Eq "Suite \"?$s\"? passed" || { echo "run $i: suite $s did not pass"; exit 1; }; done
done
echo "$out" | tail -1
protected="Package.swift fixtures Tests/LLLCoreTests/Acceptance*.swift Tests/LLLClientTests/Acceptance*.swift Tests/LLLCoreTests/TestSupport.swift scripts tasks/PROTOCOL.md docs Sources/VisuaProbe"
if ! git diff --quiet task-013-base HEAD -- $protected; then echo "protected files changed since task-013-base"; exit 1; fi
if [ -n "$(git status --porcelain -- $protected)" ]; then echo "uncommitted changes to protected files"; exit 1; fi
if grep -rn 'fatalError' Sources; then echo "stubs remain"; exit 1; fi
if grep -rnE 'import WebKit|WKWebView|NavigationSplitView|List\(' Sources/VisuaLLL; then echo "not allowed in the app"; exit 1; fi
if grep -rnE 'Process\(|LLLRunner|WatchProcess|FileManager|contentsOfFile|JSONDecoder|JSONEncoder|LLLJSON|Timer|DispatchQueue|ServerLogin|FolderBoards|AppConfigStore\(' Sources/VisuaLLL; then echo "the app target renders only"; exit 1; fi
if grep -rnE 'import (SwiftUI|AppKit)' Sources/LLLCore Sources/LLLClient; then echo "no UI imports in the libraries"; exit 1; fi
if grep -rnE 'FileManager|Process\(|import Foundation.*FileManager' Sources/LLLCore; then echo "LLLCore stays pure"; exit 1; fi
if grep -rnE 'Keychain|Security\.framework|import Security' Sources; then echo "no Keychain: the CLI stores the token"; exit 1; fi
unset LLL_TOKEN LLL_URL LLL_TEAM LLL_AGENT
mkdir -p .runs
shot() { # name, extra args… (env is inherited)
  name=$1; shift; rm -f ".runs/013-$name.png"
  .build/debug/VisuaLLL --snapshot "$PWD/.runs/013-$name.png" --snapshot-after 6 "$@" & ap=$!
  ( sleep 25; kill $ap 2>/dev/null ) & killer=$!
  wait $ap || { echo "snapshot $name did not exit 0"; exit 1; }
  kill $killer 2>/dev/null || true
  test "$(stat -f %z ".runs/013-$name.png")" -gt 30000 || { echo "snapshot $name missing or too small"; exit 1; }
}
shot board
shot add --snapshot-welcome
empty=$(mktemp -d); mkdir -p "$empty/lll" "$empty/visua-lll"
( export LLL_CONFIG_HOME="$empty/lll" VISUA_LLL_CONFIG_HOME="$empty/visua-lll"; shot welcome )
if [ -e "$empty/visua-lll/config.json" ]; then echo "the app wrote config.json although nothing was changed"; exit 1; fi
if [ -n "$(ls -A "$empty/lll")" ]; then echo "the app wrote into the lll config home"; exit 1; fi
rm -rf "$empty"
[ "$(md5 -q .runs/013-board.png .runs/013-add.png .runs/013-welcome.png | sort -u | wc -l | tr -d ' ')" = 3 ] || { echo "snapshots are identical: welcome or add screen not rendering"; exit 1; }
sleep 1
if pgrep -f 'lll --json-errors watch' >/dev/null; then echo "leftover lll watch children"; exit 1; fi
# Real remote server (docker rig, decision D12): login with a pasted token into a separate config home, then boards.
if docker info >/dev/null 2>&1 && docker image inspect lll-remote-test:1.9.0 >/dev/null 2>&1; then
  rig=$(mktemp -d)
  scripts/remote-rig.sh up "$rig" >/dev/null || { scripts/remote-rig.sh down "$rig"; echo "remote rig did not start"; exit 1; }
  probe=$(.build/debug/visua-probe add-server "$(cat "$rig/url")" --config-home "$rig/visua-home" --timeout 20 < "$rig/token") || { scripts/remote-rig.sh down "$rig"; echo "$probe" | tail -5; echo "visua-probe add-server failed"; exit 1; }
  if ! grep -q '"ok":true' <<<"$probe"; then scripts/remote-rig.sh down "$rig"; echo "$probe"; echo "login against the real server failed"; exit 1; fi
  if ! grep -q '"connection":"live"' <<<"$probe" || ! grep -q '"team":"RIG"' <<<"$probe"; then scripts/remote-rig.sh down "$rig"; echo "$probe"; echo "remote board not live"; exit 1; fi
  if [ -e "$rig/visua-home/lll/lll.toml" ]; then :; else scripts/remote-rig.sh down "$rig"; echo "lll did not write the login into the separate config home"; exit 1; fi
  scripts/remote-rig.sh down "$rig"
  echo REMOTE-CHECK-PASSED
else
  echo "REMOTE-CHECK-SKIPPED (docker or image lll-remote-test:1.9.0 not available; run this block by hand before accepting)"
fi
echo GATE-013-PASSED
```
For the director and Dan to look at: `.runs/013-welcome.png` (first run: what was found, two ways to add), `.runs/013-add.png` (the same screen with boards present), `.runs/013-board.png`. Then `swift run VisuaLLL`: Boards ▸ Add Board…, choose a folder with a `.lll.toml` (this repo works), see the board appear and get selected; paste a wrong token into the server form and read the orange sentence; right-click a sidebar row → Hide Board, then Show it again from the add screen; quit and relaunch: the folder board is still there; Remove it.

## Worker prompt (paste into opencode2)

```text
You are implementing task 013 of visua-lll: onboarding (welcome screen, add a board from a folder, add a remote server with a pasted token, plain-language states, persisted app state). Follow tasks/PROTOCOL.md (read it first). Your lll issue is VIS-21.

Then read: tasks/013-onboarding.md; docs/DECISIONS.md D12 and D14; the stubs (every fatalError("task 013") in Sources/LLLCore and Sources/LLLClient: AppConfig.swift, Plain.swift, Invocation.swift, AppConfigStore.swift, FolderBoards.swift, ServerLogin.swift, LLLRunner.swift, Workbench.swift); the director-owned tests Tests/LLLCoreTests/AcceptanceOnboardingCoreTests.swift and Tests/LLLClientTests/AcceptanceOnboardingTests.swift; the header of fixtures/bin/fake-lll; docs/DESIGN.md; and every file in Sources/VisuaLLL/. You may not edit acceptance tests, fixtures/, Package.swift, docs/, scripts/, Sources/VisuaProbe, or the public names and signatures in the stubs.

Shell note: put `lll issue comment` text in single quotes and do not use backticks inside it.

What matters most, in order:
1. The acceptance tests pass unchanged, and views stay views. The gate greps Sources/VisuaLLL and fails on Process(, LLLRunner, WatchProcess, FileManager, JSONDecoder, JSONEncoder, LLLJSON, Timer, DispatchQueue, ServerLogin, FolderBoards, AppConfigStore(, NavigationSplitView or List(. LLLCore stays pure (no FileManager, no Process). No Keychain anywhere. The token goes from the SecureField to Workbench.addServer(url:token:) to lll's stdin and nowhere else: never into config.json, a log line, a label, a comment or a command-line argument.
2. The flows work on the real CLI, and survive a relaunch.
3. The welcome screen reads as if a person wrote it, in the DESIGN.md look.

Part A (pure, LLLCore). The exact strings and rules are in AcceptanceOnboardingCoreTests.swift; copy strings from there (curly quotes ’ “ ” and ⌘ ▸ — are in the test file).
- AppConfig: init(from:) with decodeIfPresent for every key (missing = empty; unknown keys are ignored by JSONDecoder on their own); encode() with .prettyPrinted and .sortedKeys; decode(_:) via JSONDecoder; normalizeServerURL (trim whitespace and newlines, drop one trailing "/", require "http://" or "https://" plus at least one more character); the adding/removing/hiding edits as their comments say.
- Plain: return the test's strings; `connection` is nil for .live and .connecting.
- LLLCommandBuilder: `with(configHome:)` copies self and sets configHome. In `make`, after the existing environment work: `if let configHome { environment["LLL_CONFIG_HOME"] = configHome }`. `configGet(key:in:)` and `login(url:)` build their environment the same way as make (strip the same keys, LLL_AUTO_UPDATE=0, LLL_CONFIG_HOME when set) but do NOT set LLL_URL; working directory is the folder for configGet and `home` for login. Factor the shared environment code into a private helper.

Part B (LLLClient).
- LLLRunner.run(_:input:): copy run(_:) and give the process a `Pipe` as standardInput; right after `try process.run()`, `try? pipe.fileHandleForWriting.write(contentsOf: input)` then `pipe.fileHandleForWriting.closeFile()`; everything else as in run(_:). (Share the body with run(_:) through a private function taking `input: Data?` if you like.)
- AppConfigStore: as the doc comments say. defaultDirectory precedence: VISUA_LLL_CONFIG_HOME, then XDG_CONFIG_HOME + "/visua-lll", then home + "/.config/visua-lll" (empty strings count as unset). load() never throws: any error gives AppConfig(). save() creates the directory and writes atomically.
- FolderBoards.resolve: `FileManager.default.fileExists(atPath:isDirectory:)` first (not a directory → .notAFolder, without running lll). Then `config get url`, then `config get team`, each through LLLRunner.run(builder.configGet(key:in:)); trim stdout. team exit 1 → .noTeam; any other non-zero exit → .lllFailed(exitCode, diagnostic?.reason); exit 0 with an empty value → .lllFailed(0, nil).
- ServerLogin.login: create configHome with intermediate directories; `LLLRunner.run(builder.with(configHome: configHome).login(url: url), input: Data((token.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").utf8))`; exit 0 → nil, else CommandFailure(exitCode:, diagnostic:).
- Workbench:
  - init: `self.config = s.load()` (replace the placeholder line).
  - refresh(): build the server list as the doc comment says: discovery URLs with `builder`; then each config.folders entry: first `await FolderBoards.resolve(folder: path, builder: builder)`, on success update that Folder's apiURL/teamKey in config (save only if something changed), on failure keep the stored values; add its apiURL if not already listed; then each config.servers entry with `builder.with(configHome: store.configHome(for: server))`. Call Discovery.boards once per builder (the default builder with all its URLs; each remote builder with its one URL) and concatenate the ServerBoards in that order into `servers`. Reconcile as today, with two changes: a new Entry gets `serverID` (nil for the default builder, the server's id otherwise) and is created with the builder that listed it; an existing entry whose URL is in none of this refresh's lists is stopped and dropped (today it is kept; that rule stays only for a listed URL whose server failed).
  - addFolder/removeFolder/addServer/removeServer as the doc comments say. refresh() returns at once while another refresh runs, so before saving and refreshing in these four methods wait for a running one: `while isRefreshing { try? await Task.sleep(nanoseconds: 50_000_000) }`. The new server id: `String(UUID().uuidString.lowercased().prefix(8))`. On a failed login for a NEW server, remove the folder you created (store.removeFiles(of:)). addServer with a URL that normalizes to nil returns CommandFailure(exitCode: 2, diagnostic: nil) without running anything.
  - sorted and totalWaiting leave out entries whose id is in config.hiddenBoards; `hidden` lists those; hide/unhide edit config and save.
  Run `swift test --filter AcceptanceOnboarding` and `--filter AcceptanceAppConfigStore`, `--filter AcceptanceFolderBoards`, `--filter AcceptanceServerLogin` until green; then the whole `swift test`.

Part C (views, Sources/VisuaLLL). Suggested new file: WelcomeView.swift (the screen and its two cards), plus small edits in VisuaLLLApp.swift, SidebarView.swift, DetailHeader.swift and Snapshot.swift.
1. When to show the welcome screen, in the detail area (RootView.detail): when `workbench.hasRefreshed && workbench.sorted.isEmpty` (first run, or everything hidden), or when `@State var showingAdd` is true (set by Boards ▸ Add Board… with ⌘N, by a small "plus" button at the right of the sidebar's BOARDS label, and by `--snapshot-welcome`). Selecting a board turns showingAdd off. The "Discovering boards…" placeholder stays for the moment before hasRefreshed.
2. WelcomeView layout: a ScrollView; inside, a VStack(alignment: .leading, spacing: 24) with `.frame(maxWidth: 620)`, padding 32, aligned to the top-leading of the canvas.
   a. Title: "Welcome to visua-lll" when there are no boards at all, otherwise "Add a board" (.title2 semibold, Palette.text). Under it one muted sentence: "A window on your lll boards. Everything here comes from the lll command line; this app only shows it."
   b. Section label "WHAT I FOUND" (10 pt semibold, tracking 1.5, muted), then three rows, each an SF Symbol (checkmark.circle.fill in Palette.accent, or exclamationmark.circle.fill in .orange) and a sentence in .callout:
      - lll: "lll found at <lllPath>" or, orange, Plain.lllMissing.
      - servers: "<n> server(s) this Mac is logged in to" (workbench.servers.count minus remote servers), or "No lll login on this Mac yet"; if any server has a failure, a second muted line with its URL and reason.
      - boards: "<n> boards" plus ", <h> hidden" when h > 0, or "No boards yet".
   c. Card "Add a board from a project folder" (Palette.panel fill, corner radius 10, 1 pt Palette.line stroke, padding 16): one muted caption "Pick a folder that uses lll (it has an .lll.toml). The board's server and team come from lll config get in that folder." and a button "Choose Folder…". The button runs an NSOpenPanel (canChooseDirectories true, canChooseFiles false, allowsMultipleSelection false, prompt "Add Board"); on .OK: `Task { let r = await workbench.addFolder(url.path); … }`. Show the result under the button: success → select that board (selection = ref.id, showingAdd = false); failure → Plain.folderFailure(…) in orange caption. If the added board's connection becomes .needsLogin, the board's own banner (item 5) tells what to do.
   d. Card "Add a remote server": TextField("https://lll.example.com", text: $url), SecureField("Paste the token", text: $token), a Button "Add Server" disabled while url or token is empty or a login is running (show ProgressView().controlSize(.small) next to it while running), then a status line: failure → Plain.loginFailure(exitCode: f.exitCode, reason: f.diagnostic?.reason, url: url) in orange caption; success → "Logged in. Boards from <url> are in the sidebar." in Palette.accent caption, and clear the token field. Under the form the muted caption Plain.tokenHint. Clear the token field after every attempt, success or failure.
   e. When config.folders, config.servers or hidden boards are non-empty: section label "ADDED" and a row per item: folder path (or server URL, or hidden board name) in caption monospaced, a small "Remove" (or "Show" for a hidden board) plain button at the trailing edge. Remove calls workbench.removeFolder / removeServer; Show calls unhide.
3. Sidebar: a plus button (Image(systemName: "plus"), muted, .buttonStyle(.plain), .help("Add Board…")) at the right of the BOARDS count. Right-click a row: `.contextMenu { Button("Hide Board") { workbench.hide(boardID: entry.id) } }`. When sorted is empty, the rows area shows one muted caption "No boards yet" (the welcome screen in the detail area does the explaining; delete SidebarEmptyState or shrink it to that line). Remote boards (entry.serverID != nil) get a tiny "antenna.radiowaves.left.and.right" symbol after the name, muted, with .help(the server URL).
4. Menu: in CommandMenu("Boards") add Button("Add Board…") { showingAdd = true } with ⌘N, above Refresh. (showingAdd must live where the menu can reach it: in the App as @State, passed down as a Binding like `mode`.)
5. Plain words where states appear: ConnectionBanner uses `Plain.connection(state.connection, url: entry.ref.apiURL, remote: entry.serverID != nil)` (nil → no banner); the sidebar dot's .help uses the same text, or "Live" / "Connecting…". Pass the entry (or url + remote) into ConnectionBanner.
6. Snapshot: add the flag `--snapshot-welcome` to Snapshot.parse (a Bool); when set, showingAdd = true after the refresh (the VIS board is still selected if present, so the title reads "Add a board"). Snapshot mode must never open an NSOpenPanel.

Check yourself as you go (do NOT source agent-inkling.env for the app):
  swift build && .build/debug/VisuaLLL --snapshot "$PWD/.runs/try-add.png" --snapshot-after 6 --snapshot-welcome; ls -la .runs/try-add.png
  e=$(mktemp -d); mkdir -p $e/lll $e/visua-lll; LLL_CONFIG_HOME=$e/lll VISUA_LLL_CONFIG_HOME=$e/visua-lll .build/debug/VisuaLLL --snapshot "$PWD/.runs/try-welcome.png" --snapshot-after 6; ls -la .runs/try-welcome.png $e/visua-lll
  (the second run must find no servers and must not create $e/visua-lll/config.json)
  To try the real folder flow without clicking: VISUA_LLL_CONFIG_HOME=$e/visua-lll .build/debug/visua-probe   (shows this machine's boards) and, for the logic only, `swift test --filter AcceptanceOnboardingWorkbench`.

Your call (decide and move on): spacing, symbols, file split, private names, wording not pinned by a test, how the ADDED rows look.

Not in this task: reordering boards (the boardOrder field stays unused), search, keyboard navigation, writing to lll (no claim/comment/close: D10), notifications, a Keychain, starting or stopping lll servers, parsing .lll.toml yourself. Ideas go under "Later" in NOTES.md.

Steps (each ends with a command you run and show):
1. NOTES.md plan; claim VIS-21.
2. Part A. `swift test --filter AcceptanceOnboardingCore`. Commit when green.
3. Part B without the Workbench changes. `swift test --filter "AcceptanceAppConfigStore|AcceptanceFolderBoards|AcceptanceServerLogin"`. Commit when green.
4. Workbench changes. `swift test --filter AcceptanceOnboardingWorkbench` then the whole `swift test`. Commit when green.
5. Part C. `swift build`; the two snapshot commands above; commit.
6. `scripts/gate.sh 013` must end with GATE-013-PASSED (it also starts a throwaway lll server in docker and logs in to it with the probe; if that part prints REMOTE-CHECK-SKIPPED, say so at the end). Then finish as PROTOCOL.md says, ending with what you could not verify (everything visual, the folder chooser, the real paste-a-token flow).

A SwiftUI "unable to type-check this expression in reasonable time" error: split the body into smaller computed properties or subviews. A compile or concurrency error that survives two attempts: ask the director with the exact error.
```

## Review notes (director)
- (planner, before launch) Design: config home on the builder (D14), `Entry.serverID`, one JSON file via `AppConfigStore`, plain words in `LLLCore.Plain`. The remote check in the gate uses `scripts/remote-rig.sh` (docker image `lll-remote-test:1.9.0`, about 4 s up, self-cleaning); it prints REMOTE-CHECK-SKIPPED when docker is unavailable, so the orchestrator should grep the gate log for REMOTE-CHECK-PASSED before accepting. Existing tests were not changed; `fake-lll` only gained modes (its `env x` line has one more field). Known flake to watch: snapshot pictures identical (seen in 012).
- 2026-12-05 (orchestrator): accepted at 1da776e. Gate rerun: GATE-013-PASSED, REMOTE-CHECK-PASSED. Worker found a planner-written test step that could not pass (the fake accepted any token), proposed option (a), and waited; orchestrator committed its repair and re-tagged the base. Snapshots: welcome screen lists what it found (lll path, login, boards) with folder and remote-server cards; same screen reachable from the sidebar + button.
