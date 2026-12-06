import Foundation
import LLLCore

// Signatures are director-provided (task 013). Workers: fill in the bodies; do not change
// names, parameters or return types. FileManager is allowed here (LLLClient), never in LLLCore.

/// Reads and writes `config.json` in the app's config directory, and names the per-server
/// lll config homes under it (decision D12).
public struct AppConfigStore: Sendable {
    /// The app's directory, for example `~/.config/visua-lll`.
    public let directory: URL
    public init(directory: URL) { self.directory = directory }

    /// `$VISUA_LLL_CONFIG_HOME` if set and non-empty; else `$XDG_CONFIG_HOME/visua-lll` if set and
    /// non-empty; else `<home>/.config/visua-lll`. (`VISUA_LLL_CONFIG_HOME` exists for tests and snapshots.)
    public static func defaultDirectory(environment: [String: String], home: String) -> URL {
        if let value = environment["VISUA_LLL_CONFIG_HOME"], !value.isEmpty {
            return URL(fileURLWithPath: value)
        }
        if let value = environment["XDG_CONFIG_HOME"], !value.isEmpty {
            return URL(fileURLWithPath: value).appendingPathComponent("visua-lll")
        }
        return URL(fileURLWithPath: home).appendingPathComponent(".config/visua-lll")
    }

    /// `<directory>/config.json`
    public var fileURL: URL { directory.appendingPathComponent("config.json") }
    /// `<directory>/hooks`
    public var hooksDirectory: URL { directory.appendingPathComponent("hooks") }
    /// `<directory>/servers`
    public var serversDirectory: URL { directory.appendingPathComponent("servers") }
    /// `<directory>/servers/<server.id>` as a path string: the server's `LLL_CONFIG_HOME`.
    public func configHome(for server: AppConfig.RemoteServer) -> String {
        serversDirectory.appendingPathComponent(server.id).path
    }

    /// Missing or unreadable or undecodable file: `AppConfig()`. Never throws.
    public func load() -> AppConfig {
        guard let data = try? Data(contentsOf: fileURL) else { return AppConfig() }
        return (try? AppConfig.decode(data)) ?? AppConfig()
    }
    /// Creates `directory` if needed and writes `config.encode()` atomically.
    public func save(_ config: AppConfig) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try config.encode()
        try data.write(to: fileURL, options: .atomic)
    }
    /// Removes the server's config home folder (and the token lll stored in it). Missing folder: no error.
    public func removeFiles(of server: AppConfig.RemoteServer) throws {
        let home = URL(fileURLWithPath: configHome(for: server))
        if FileManager.default.fileExists(atPath: home.path) {
            try FileManager.default.removeItem(at: home)
        }
    }
}
