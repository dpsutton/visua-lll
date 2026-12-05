import Foundation
import LLLCore

// Signatures are director-provided (task 007). Workers: fill in the bodies; do not change
// names, parameters or return types.

/// Why a one-shot command gave no value.
public struct CommandFailure: Error, Equatable, Sendable {
    public var exitCode: Int32
    public var diagnostic: Diagnostic?
    public init(exitCode: Int32, diagnostic: Diagnostic?) { self.exitCode = exitCode; self.diagnostic = diagnostic }
}

/// One-shot reads for one board. Stateless; every call runs one or more `lll` commands.
public struct BoardClient: Sendable {
    public var board: BoardRef
    public var builder: LLLCommandBuilder
    public init(board: BoardRef, builder: LLLCommandBuilder) { self.board = board; self.builder = builder }

    /// Shared path: a non-zero exit is a failure carrying the diagnostic; a decode error
    /// is a failure with exitCode 0 and no diagnostic.
    private func decodeOrFailure<T: Decodable>(_ result: RunResult, _ decode: (Data) throws -> T) -> Result<T, CommandFailure> {
        if result.exitCode != 0 {
            return .failure(CommandFailure(exitCode: result.exitCode, diagnostic: result.diagnostic))
        }
        do {
            return .success(try decode(result.stdout))
        } catch {
            return .failure(CommandFailure(exitCode: 0, diagnostic: nil))
        }
    }

    /// Every issue of the board: `issue list` page 1, 2, … until `page >= totalPages` (or an empty page).
    public func allIssues() async -> Result<[Issue], CommandFailure> {
        var all: [Issue] = []
        var page = 1
        while true {
            let result = await LLLRunner.run(builder.issueList(board, page: page))
            let outcome = decodeOrFailure(result) { try LLLJSON.decode(ListEnvelope<Issue>.self, from: $0) }
            let env: ListEnvelope<Issue>
            switch outcome {
            case .success(let v): env = v
            case .failure(let f): return .failure(f)
            }
            all.append(contentsOf: env.items)
            if env.items.isEmpty || env.page >= env.totalPages {
                return .success(all)
            }
            page += 1
        }
    }

    public func members() async -> Result<[Member], CommandFailure> {
        let result = await LLLRunner.run(builder.memberList(apiURL: board.apiURL))
        return decodeOrFailure(result) { try LLLJSON.decode(ListEnvelope<Member>.self, from: $0).items }
    }

    public func whoami() async -> Result<Identity, CommandFailure> {
        let result = await LLLRunner.run(builder.whoami(apiURL: board.apiURL))
        return decodeOrFailure(result) { try LLLJSON.decode(Identity.self, from: $0) }
    }

    /// `.success(nil)` means the issue does not exist (exit code 3).
    public func issueDetail(key: String) async -> Result<IssueDetail?, CommandFailure> {
        let result = await LLLRunner.run(builder.issueView(board, key: key))
        if result.exitCode == 3 {
            return .success(nil)
        }
        return decodeOrFailure(result) { try LLLJSON.decode(IssueDetail.self, from: $0) }
    }

    public func search(_ text: String) async -> Result<[SearchHit], CommandFailure> {
        let result = await LLLRunner.run(builder.search(board, text: text))
        return decodeOrFailure(result) { try LLLJSON.decode(ListEnvelope<SearchHit>.self, from: $0).items }
    }

    /// The raw Markdown body of a doc.
    public func docBody(slug: String) async -> Result<String, CommandFailure> {
        let result = await LLLRunner.run(builder.docRaw(board, slug: slug))
        if result.exitCode != 0 {
            return .failure(CommandFailure(exitCode: result.exitCode, diagnostic: result.diagnostic))
        }
        return .success(String(decoding: result.stdout, as: UTF8.self))
    }
}
