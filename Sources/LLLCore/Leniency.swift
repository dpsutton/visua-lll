import Foundation

/// The single shared set of lenient decoders. A missing key, a JSON null,
/// or a value of the wrong type never throws:
///   strings → "", ints → 0, bools → false, arrays → [], dicts → [:],
///   dates and optionals → nil. Numbers may arrive as 2 or 2.0.
extension KeyedDecodingContainer where Key: CodingKey {
    func str(_ key: Key) -> String {
        (try? decodeIfPresent(String.self, forKey: key)) ?? ""
    }

    func int(_ key: Key) -> Int {
        if let v = (try? decodeIfPresent(Int.self, forKey: key)) { return v }
        if let v = (try? decodeIfPresent(Double.self, forKey: key)) { return Int(v) }
        return 0
    }

    func double(_ key: Key) -> Double {
        if let v = (try? decodeIfPresent(Double.self, forKey: key)) { return v }
        if let v = (try? decodeIfPresent(Int.self, forKey: key)) { return Double(v) }
        return 0
    }

    func bool(_ key: Key) -> Bool {
        (try? decodeIfPresent(Bool.self, forKey: key)) ?? false
    }

    func list<T: Decodable>(_ key: Key) -> [T] {
        (try? decodeIfPresent([T].self, forKey: key)) ?? []
    }

    func dict<T: Decodable>(_ key: Key) -> [String: T] {
        (try? decodeIfPresent([String: T].self, forKey: key)) ?? [:]
    }

    func date(_ key: Key) -> Date? {
        LLLDate.parse(str(key))
    }

    func opt<T: Decodable>(_ key: Key) -> T? {
        (try? decodeIfPresent(T.self, forKey: key)) ?? nil
    }
}
