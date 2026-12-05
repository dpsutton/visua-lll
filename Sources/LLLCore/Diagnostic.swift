import Foundation

/// A structured `--json-errors` diagnostic.
public struct Diagnostic: Equatable, Sendable, Decodable {
    public var reason: String
    public var exitCode: Int
    public var httpStatus: Int

    public init(reason: String, exitCode: Int, httpStatus: Int) {
        self.reason = reason
        self.exitCode = exitCode
        self.httpStatus = httpStatus
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        reason = c.str(.reason)
        exitCode = c.int(.exitCode)
        httpStatus = c.int(.httpStatus)
    }

    /// Looks at the LAST non-empty line of `stderr` and returns the diagnostic
    /// if that line is JSON of the form
    /// `{"error":{"reason":…,"exit_code":…,"http_status":…}}`.
    public static func parse(stderr: String) -> Diagnostic? {
        let lastLine = stderr
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .last { !$0.isEmpty }
        guard let lastLine, let data = lastLine.data(using: .utf8) else { return nil }
        guard let env = try? JSONDecoder().decode(Envelope.self, from: data) else { return nil }
        return Diagnostic(reason: env.reason, exitCode: env.exitCode, httpStatus: env.httpStatus)
    }

    private enum CodingKeys: String, CodingKey {
        case reason
        case exitCode = "exit_code"
        case httpStatus = "http_status"
    }

    private struct Envelope: Decodable {
        let reason: String
        let exitCode: Int
        let httpStatus: Int

        private enum OuterKeys: String, CodingKey {
            case error
        }

        private enum ErrorKeys: String, CodingKey {
            case reason
            case exitCode = "exit_code"
            case httpStatus = "http_status"
        }

        init(from decoder: Decoder) throws {
            let outer = try decoder.container(keyedBy: OuterKeys.self)
            guard outer.contains(.error) else {
                throw DecodingError.dataCorruptedError(forKey: .error, in: outer,
                                                        debugDescription: "missing error")
            }
            let c = try outer.nestedContainer(keyedBy: ErrorKeys.self, forKey: .error)
            let r = c.str(.reason)
            guard !r.isEmpty else {
                throw DecodingError.dataCorruptedError(forKey: .reason, in: c,
                                                        debugDescription: "empty reason")
            }
            reason = r
            exitCode = c.int(.exitCode)
            httpStatus = c.int(.httpStatus)
        }
    }
}
