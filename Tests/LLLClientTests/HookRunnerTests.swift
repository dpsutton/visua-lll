// Task 027: the runner. One @Test per example row in tasks/027-hooks.md (rows 11-18).
import Foundation
import Testing
import LLLCore
@testable import LLLClient

@MainActor
@Suite(.timeLimit(.minutes(1)), .serialized) struct HookRunnerTests {

    // MARK: - helpers

    private func tempDir(_ name: String) throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("hooks-test-\(name)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func writeHook(_ dir: URL, _ name: String, _ body: String) throws {
        let path = dir.appendingPathComponent(name)
        try body.write(to: path, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path.path)
    }

    private func writeFile(_ dir: URL, _ name: String, _ body: String, executable: Bool) throws {
        let path = dir.appendingPathComponent(name)
        try body.write(to: path, atomically: true, encoding: .utf8)
        if executable {
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path.path)
        }
    }

    private func derivedEnvelope(_ key: String, team: String = "VIS", name: String = "VIS") -> HookEnvelope {
        HookEnvelope(board: "http://a:1#VIS", team: team, name: name,
                     payload: .derived(.startedWaitingForMe(key: key, title: key)))
    }

    // MARK: - rows

    @Test func row11_missingDirectoryGivesEmptyNotCreated() throws {
        let tmp = try tempDir("row11")
        let missing = tmp.appendingPathComponent("none")
        let runner = HookRunner(directory: missing, environment: [:])
        runner.rescan()
        #expect(runner.hooks == [])
        #expect(!runner.isActive)
        #expect(!FileManager.default.fileExists(atPath: missing.path))
    }

    @Test func row12_rescanListsExecutableRegularFiles() throws {
        let tmp = try tempDir("row12")
        try writeHook(tmp, "a.sh", "#!/bin/sh\n")
        try writeFile(tmp, "b.txt", "not executable\n", executable: false)
        try writeHook(tmp, ".hidden", "#!/bin/sh\n")
        try FileManager.default.createDirectory(at: tmp.appendingPathComponent("d"), withIntermediateDirectories: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o755],
                                               ofItemAtPath: tmp.appendingPathComponent("d").path)
        let runner = HookRunner(directory: tmp, environment: [:])
        runner.rescan()
        #expect(runner.hooks.map(\.name) == ["a.sh"])
    }

    @Test func row13_hookSeesStdinAndEnvAndAnswers() async throws {
        let tmp = try tempDir("row13")
        try writeHook(tmp, "a.sh",
                      "#!/bin/sh\ncat > \"$0.in\"\necho \"$VISUA_LLL_BOARD\" > \"$0.env\"\necho '{\"notify\":true,\"body\":\"got it\"}'\n")
        let runner = HookRunner(directory: tmp, environment: ["PATH": "/usr/bin:/bin"])
        var received: [RuleAction] = []
        runner.onActions = { received.append(contentsOf: $0) }
        runner.rescan()
        let envelope = derivedEnvelope("T-1")
        runner.dispatch([envelope])
        await runner.drain()
        let stdin = try String(contentsOf: tmp.appendingPathComponent("a.sh.in"), encoding: .utf8)
        #expect(stdin == envelope.encodedLine() + "\n")
        let env = try String(contentsOf: tmp.appendingPathComponent("a.sh.env"), encoding: .utf8)
        #expect(env == "http://a:1#VIS\n")
        #expect(received == [RuleAction(title: "VIS", body: "got it", notify: true, sound: false, bounce: false)])
        let status = runner.hooks[0]
        #expect(status.runs == 1)
        #expect(status.failures == 0)
        #expect(status.lastOutcome == .ok(actions: 1))
        #expect(status.lastRun != nil)
    }

    @Test func row14_failingHookReportsFailure() async throws {
        let tmp = try tempDir("row14")
        try writeHook(tmp, "a.sh", "#!/bin/sh\necho oops >&2\nexit 3\n")
        let runner = HookRunner(directory: tmp, environment: ["PATH": "/usr/bin:/bin"])
        var received: [RuleAction] = []
        runner.onActions = { received.append(contentsOf: $0) }
        runner.rescan()
        runner.dispatch([derivedEnvelope("T-1")])
        await runner.drain()
        #expect(received.isEmpty)
        let status = runner.hooks[0]
        #expect(status.lastOutcome == .failed(exitCode: 3, stderr: "oops"))
        #expect(status.failures == 1)
    }

    @Test func row15_slowHookIsKilledAfterTimeout() async throws {
        let tmp = try tempDir("row15")
        try writeHook(tmp, "a.sh", "#!/bin/sh\nsleep 30\n")
        let runner = HookRunner(directory: tmp, environment: ["PATH": "/usr/bin:/bin"], timeout: 0.5)
        runner.rescan()
        runner.dispatch([derivedEnvelope("T-1")])
        let started = Date()
        await runner.drain()
        #expect(Date().timeIntervalSince(started) < 5)
        let status = runner.hooks[0]
        #expect(status.lastOutcome == .timedOut)
        #expect(status.failures == 1)
    }

    @Test func row16_largeOutputIsCapped() async throws {
        let tmp = try tempDir("row16")
        try writeHook(tmp, "a.sh",
                      "#!/bin/sh\necho '{\"notify\":true}'\nhead -c 300000 /dev/zero | tr '\\0' x\n")
        let runner = HookRunner(directory: tmp, environment: ["PATH": "/usr/bin:/bin"])
        var received: [RuleAction] = []
        runner.onActions = { received.append(contentsOf: $0) }
        runner.rescan()
        runner.dispatch([derivedEnvelope("T-1")])
        await runner.drain()
        let status = runner.hooks[0]
        #expect(status.lastOutcome == .ok(actions: 1))
        #expect(received.count == 1)
        #expect(received[0].notify == true)
    }

    @Test func row17_appendsAcrossDispatches() async throws {
        let tmp = try tempDir("row17")
        try writeHook(tmp, "a.sh", "#!/bin/sh\ncat >> \"$0.in\"\n")
        let runner = HookRunner(directory: tmp, environment: ["PATH": "/usr/bin:/bin"])
        runner.rescan()
        for key in ["T-1", "T-2", "T-3"] {
            runner.dispatch([derivedEnvelope(key)])
        }
        await runner.drain()
        let text = try String(contentsOf: tmp.appendingPathComponent("a.sh.in"), encoding: .utf8)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        #expect(lines.count == 3)
        #expect(lines[0].contains("T-1"))
        #expect(lines[1].contains("T-2"))
        #expect(lines[2].contains("T-3"))
        #expect(runner.hooks[0].runs == 3)
        #expect(runner.hooks[0].failures == 0)
    }

    @Test func row18_batchesLimitConcurrency() async throws {
        let tmp = try tempDir("row18")
        for i in 1...6 {
            try writeHook(tmp, "h\(i).sh", "#!/bin/sh\nsleep 0.3\n")
        }
        let runner = HookRunner(directory: tmp, environment: ["PATH": "/usr/bin:/bin"], maxConcurrent: 2)
        runner.rescan()
        let started = Date()
        runner.dispatch([derivedEnvelope("T-1")])
        await runner.drain()
        #expect(Date().timeIntervalSince(started) >= 0.8)
        #expect(runner.hooks.count == 6)
        for status in runner.hooks {
            #expect(status.runs == 1)
            #expect(status.failures == 0)
        }
    }

    @Test func row19_workbenchRescanAndEmptyDispatch() async throws {
        let tmp = try tempDir("row19")
        let missing = tmp.appendingPathComponent("hooks")
        try FileManager.default.createDirectory(at: missing, withIntermediateDirectories: true)
        let hooks = missing.appendingPathComponent("a.sh")
        try "#!/bin/sh\nexit 0\n".write(to: hooks, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hooks.path)
        let w = Workbench(environment: [:], home: NSTemporaryDirectory(),
                          builderOverride: Fake.builder(), urlsOverride: ["http://a:1"],
                          store: AppConfigStore(directory: tmp))
        await w.refresh()
        await waitUntil("board live") { w.entries.allSatisfy { $0.session.state.connection == .live } }
        #expect(w.hooks.hooks.map(\.name) == ["a.sh"])
        #expect(w.hooks.isActive)
        // A second workbench with no hooks folder: inactive after refresh.
        let tmp2 = try tempDir("row19b")
        let w2 = Workbench(environment: [:], home: NSTemporaryDirectory(),
                           builderOverride: Fake.builder(), urlsOverride: ["http://a:1"],
                           store: AppConfigStore(directory: tmp2))
        await w2.refresh()
        await waitUntil("board live (w2)") { w2.entries.allSatisfy { $0.session.state.connection == .live } }
        #expect(w2.hooks.hooks == [])
        #expect(!w2.hooks.isActive)
        // First evaluation records state only; no flood of events. No hooks fire.
        #expect(w.evaluateRules(now: Date()) == [])
        #expect(w.evaluateRules(now: Date()) == [])
        w.stopAll()
        w2.stopAll()
    }
}
