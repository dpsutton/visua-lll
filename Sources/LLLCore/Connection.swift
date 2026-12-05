import Foundation

/// The board's connection state. `.connecting` is the initial state;
/// `.offline(_)` carries a diagnostic when the CLI emitted one.
public enum Connection: Equatable, Sendable {
    case connecting
    case live
    case reconnecting
    case offline(Diagnostic?)
    case needsLogin
}
