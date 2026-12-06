import Foundation
import AppKit
import LLLClient

/// Renders the running app's first visible window to a PNG and exits.
/// Used to review the UI without a person at the screen.
enum Snapshot {
    struct Config {
        let path: String
        let delay: Double
        let mode: Mode?
        let issueKey: String?
        let welcome: Bool
        let searchQuery: String?
        let holdGraph: Bool
        let graphDirection: String?
    }

    /// Parses `--snapshot <path> [--snapshot-after SECONDS] [--snapshot-mode board|attention|activity|graph]
    /// [--snapshot-issue KEY] [--snapshot-welcome] [--snapshot-search TEXT] [--snapshot-hold-graph]
    /// [--snapshot-graph-direction logjam|unlocks]`
    /// from the command line.
    static func parse(_ arguments: [String]) -> Config? {
        var path: String?
        var delay = 6.0
        var mode: Mode?
        var issueKey: String?
        var welcome = false
        var searchQuery: String?
        var holdGraph = false
        var graphDirection: String? = nil
        var i = 0
        while i < arguments.count {
            let argument = arguments[i]
            if argument == "--snapshot", i + 1 < arguments.count {
                path = arguments[i + 1]
                i += 2
            } else if argument == "--snapshot-after", i + 1 < arguments.count {
                if let value = Double(arguments[i + 1]) { delay = value }
                i += 2
            } else if argument == "--snapshot-mode", i + 1 < arguments.count {
                mode = Mode(rawValue: arguments[i + 1])
                i += 2
            } else if argument == "--snapshot-issue", i + 1 < arguments.count {
                issueKey = arguments[i + 1]
                i += 2
            } else if argument == "--snapshot-welcome" {
                welcome = true
                i += 1
            } else if argument == "--snapshot-hold-graph" {
                holdGraph = true
                i += 1
            } else if argument == "--snapshot-graph-direction", i + 1 < arguments.count {
                if arguments[i + 1] == "logjam" || arguments[i + 1] == "unlocks" {
                    graphDirection = arguments[i + 1]
                }
                i += 2
            } else if argument == "--snapshot-search", i + 1 < arguments.count {
                searchQuery = arguments[i + 1]
                i += 2
            } else {
                i += 1
            }
        }
        guard let path else { return nil }
        return Config(path: path, delay: delay, mode: mode, issueKey: issueKey, welcome: welcome, searchQuery: searchQuery, holdGraph: holdGraph, graphDirection: graphDirection)
    }

    /// After `delay` seconds, renders the first visible window to `path` and exits.
    /// Any failure exits with code 2; success exits with code 0.
    @MainActor
    static func run(path: String, delay: Double, workbench: Workbench) {
        Task {
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            let window = NSApp.windows.first { $0.isVisible }
            guard let view = window?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
                exit(2)
            }
            view.cacheDisplay(in: view.bounds, to: rep)
            guard let png = rep.representation(using: .png, properties: [:]) else {
                exit(2)
            }
            do {
                try png.write(to: URL(fileURLWithPath: path))
            } catch {
                exit(2)
            }
            workbench.stopAll()
            exit(0)
        }
    }
}
