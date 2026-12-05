import Foundation

/// RFC3339-UTC timestamp parser for the lll contract. Timestamps arrive as
/// "2026-10-08T03:02:11.982Z" (with fraction), "2026-10-08T03:02:11Z",
/// or with a space instead of T ("2026-10-08 03:02:11.982Z") — plus empty
/// strings, which decode to nil.
enum LLLDate {
    private static let formatterWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let formatterWithoutFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parse(_ s: String) -> Date? {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        // Normalize the space form PocketBase stores (and time flags accept)
        // to the T form before trying the formatters.
        let normalized = trimmed.replacingFirst(" ", with: "T")
        if let d = formatterWithFractional.date(from: normalized) { return d }
        if let d = formatterWithoutFractional.date(from: normalized) { return d }
        return nil
    }
}

extension String {
    /// Replaces the FIRST occurrence of `target` — timestamps have at most
    /// one date/time separator, so a simple first-replacement is enough.
    func replacingFirst(_ target: String, with replacement: String) -> String {
        guard let range = self.range(of: target) else { return self }
        return self.replacingCharacters(in: range, with: replacement)
    }
}
