import Foundation
import LLLCore
import LLLClient

// visua-probe: a headless end-to-end check of the data path against the real lll CLI (task 008).
// Workers: implement `run` as described in tasks/008-discovery-probe.md.

@main
@MainActor
struct Probe {
    static func main() async {
        setvbuf(stdout, nil, _IOLBF, 0)

        var timeout: TimeInterval = 20
        var watch: TimeInterval = 0
        var args = Array(CommandLine.arguments.dropFirst())
        while !args.isEmpty {
            let arg = args.removeFirst()
            if arg == "--timeout", let value = args.first {
                args.removeFirst()
                timeout = TimeInterval(value) ?? 20
            } else if arg == "--watch", let value = args.first {
                args.removeFirst()
                watch = TimeInterval(value) ?? 0
            }
        }

        let env = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        guard let lll = Discovery.locateLLL(environment: env) else {
            print(jsonLine(["type": "error", "message": "lll not found"]))
            exit(1)
        }
        var builder = LLLCommandBuilder(executable: lll, baseEnvironment: env, home: home)
        var urls = Discovery.serverURLs(environment: env, home: home)

        // Task 013 (director-owned): `visua-probe add-server URL --config-home DIR` with the token on stdin.
        // Logs that config home in to URL (decision D12), then lists and watches its boards as below.
        if CommandLine.arguments.dropFirst().first == "add-server" {
            let rest = Array(CommandLine.arguments.dropFirst(2))
            guard let url = rest.first, let i = rest.firstIndex(of: "--config-home"), i + 1 < rest.count else {
                print(jsonLine(["type": "error", "message": "usage: visua-probe add-server URL --config-home DIR < token"]))
                exit(2)
            }
            let configHome = rest[i + 1]
            let token = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
            if let failure = await ServerLogin.login(url: url, token: token, configHome: configHome, builder: builder) {
                print(jsonLine(["type": "login", "ok": false, "url": url, "exitCode": failure.exitCode,
                                "reason": failure.diagnostic?.reason ?? ""]))
                exit(1)
            }
            print(jsonLine(["type": "login", "ok": true, "url": url, "configHome": configHome]))
            builder = builder.with(configHome: configHome)
            urls = [url]
        }

        let servers = await Discovery.boards(urls: urls, builder: builder)

        for server in servers {
            if let failure = server.failure {
                print(jsonLine(["type": "server", "url": server.url, "ok": false,
                                "exitCode": failure.exitCode, "reason": failure.diagnostic?.reason ?? ""]))
            } else {
                print(jsonLine(["type": "server", "url": server.url, "ok": true,
                                "teams": server.teams.map(\.key)]))
            }
        }

        let sessions = servers.flatMap { $0.boards }.map { BoardSession(board: $0, builder: builder) }
        for session in sessions { session.start() }

        let deadline = Date().addingTimeInterval(timeout)
        while sessions.contains(where: { $0.state.connection == .connecting }) && Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        func boardDict(_ session: BoardSession) -> [String: Any] {
            let summary = sidebarSummary(session.state)
            let connection: String
            switch session.state.connection {
            case .connecting: connection = "connecting"
            case .live: connection = "live"
            case .reconnecting: connection = "reconnecting"
            case .offline: connection = "offline"
            case .needsLogin: connection = "needsLogin"
            }
            return ["type": "board", "url": session.board.apiURL, "team": session.board.teamKey,
                    "connection": connection, "issues": session.state.issues.count,
                    "inProgress": summary.inProgress, "inReview": summary.inReview,
                    "waitingForMe": summary.waitingForMe, "activeBots": summary.activeBots,
                    "me": session.state.me?.name ?? ""]
        }

        let lastPrinted = sessions.map { jsonLine(boardDict($0)) }
        for line in lastPrinted { print(line) }

        if watch > 0 {
            var previous = lastPrinted
            let watchDeadline = Date().addingTimeInterval(watch)
            while Date() < watchDeadline {
                try? await Task.sleep(nanoseconds: 100_000_000)
                for (i, session) in sessions.enumerated() {
                    let line = jsonLine(boardDict(session))
                    if line != previous[i] {
                        print(line)
                        previous[i] = line
                    }
                }
            }
        }

        for session in sessions { session.stop() }
        exit(0)
    }

    static func jsonLine(_ dict: [String: Any]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys])
        return String(data: data, encoding: .utf8) ?? ""
    }
}
