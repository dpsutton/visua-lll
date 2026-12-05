import Foundation

/// The one entry point for all JSON decoding in LLLCore. No key or date
/// strategies: each type decodes its own snake_case keys with explicit
/// CodingKeys, and dates go through LLLDate.parse.
public enum LLLJSON {
    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try JSONDecoder().decode(T.self, from: data)
    }
}
