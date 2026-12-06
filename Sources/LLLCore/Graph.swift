import Foundation

// Signatures are director-provided (task 018). Workers: fill in the bodies; do not change
// names, parameters or return types. Rules: this file's comments and
// Tests/LLLCoreTests/AcceptanceGraphTests.swift, which pins every example.

/// What a node stands for. `open`: an open issue on this board (state.isOpen, so unknown states
/// count as open, as `columns` does). `closed`: a done or cancelled issue on this board that an open
/// issue points at (a blocker or a parent), drawn as a faded ghost. `missing`: an id an open issue
/// points at that is not in `state.issues` (another team, or deleted), drawn as a tiny ghost.
public enum GraphNodeKind: Equatable, Hashable, Sendable {
    case open, closed, missing
}

/// `blocks`: A → B where B.blockedBy contains A ("B waits for A"). `parent`: P → C where C.parent == P.
public enum GraphEdgeKind: Equatable, Hashable, Sendable {
    case blocks, parent
}

public struct GraphNode: Equatable, Hashable, Sendable {
    /// The issue id, or for `.missing` the unresolved id itself.
    public var id: String
    /// The issue key; "" for `.missing`.
    public var key: String
    public var kind: GraphNodeKind
    /// 0 for roots; otherwise 1 + the greatest layer among its predecessors over kept `blocks` edges.
    public var layer: Int
    /// 0-based position within the layer (see `graph` for the order).
    public var order: Int
    /// Open and not blocked (`isBlocked` false: every blocker is on the board and closed). False for ghosts.
    public var ready: Bool
    /// `unblockCounts(of:in:)` for open nodes; 0 for ghosts.
    public var directUnblocks: Int
    public var transitiveUnblocks: Int

    public init(id: String, key: String, kind: GraphNodeKind, layer: Int, order: Int, ready: Bool,
                directUnblocks: Int, transitiveUnblocks: Int) {
        self.id = id; self.key = key; self.kind = kind; self.layer = layer; self.order = order
        self.ready = ready; self.directUnblocks = directUnblocks; self.transitiveUnblocks = transitiveUnblocks
    }
}

public struct GraphEdge: Equatable, Hashable, Sendable {
    public var from: String
    public var to: String
    public var kind: GraphEdgeKind
    /// True for a `blocks` edge that was cut to break a cycle (it does not take part in layering).
    public var cycle: Bool

    public init(from: String, to: String, kind: GraphEdgeKind, cycle: Bool = false) {
        self.from = from; self.to = to; self.kind = kind; self.cycle = cycle
    }
}

/// How many open issues finishing one issue would set free.
public struct UnblockCounts: Equatable, Sendable {
    /// Issues for which this one is the only blocker still open.
    public var direct: Int
    /// The whole cascade: direct, plus what becomes ready once those are finished, and so on.
    public var transitive: Int
    public init(direct: Int, transitive: Int) { self.direct = direct; self.transitive = transitive }
    public static let zero = UnblockCounts(direct: 0, transitive: 0)
}

public struct GraphModel: Equatable, Sendable {
    /// Sorted by (layer, order).
    public var nodes: [GraphNode]
    /// Any stable order; tests compare as a set.
    public var edges: [GraphEdge]
    /// 1 + the greatest layer; 0 when there are no nodes.
    public var layerCount: Int
    /// Number of open nodes with `ready` true.
    public var readyCount: Int
    /// The open node with the greatest `transitiveUnblocks`, ties broken by the sort key below;
    /// nil when no open node unblocks anything.
    public var bottleneck: GraphNode?

    public init(nodes: [GraphNode], edges: [GraphEdge], layerCount: Int, readyCount: Int, bottleneck: GraphNode?) {
        self.nodes = nodes; self.edges = edges; self.layerCount = layerCount
        self.readyCount = readyCount; self.bottleneck = bottleneck
    }
}

/// The layered graph of a board's open work.
///
/// Nodes: every open issue on the board; plus, for every id an open issue names in `blockedBy` or
/// `parent` that is not itself an open issue on the board, one ghost node: `.closed` when the id is
/// in `state.issues`, `.missing` otherwise.
///
/// Edges: for each open issue w and each distinct id a in w.blockedBy with a != w.id, a `blocks`
/// edge a → w (a may be a ghost). For each open w with a non-empty parent p != w.id, a `parent` edge
/// p → w. Both kinds may exist between the same pair. Ghosts never have incoming edges.
///
/// Sort key of a node, in this order of components: kind (`.open` first, then `.closed`, then
/// `.missing`); then for board issues priority rank then number, exactly as `columns` sorts
/// (1, 2, 3, 4, then 0; then `number` ascending); `.missing` nodes by id.
///
/// Layering uses `blocks` edges only (parent edges are drawn but do not move nodes). Kahn's algorithm
/// with cycle cuts:
///   remaining = all nodes
///   while remaining is not empty:
///     sources = nodes in remaining with no kept blocks edge coming from a node in remaining
///     if sources is empty (every remaining node is on or behind a cycle):
///       v = the node in remaining with the smallest sort key
///       mark every blocks edge u → v with u in remaining as `cycle` (cut: ignored from here on)
///       sources = [v]
///     for each v in sources: layer(v) = 0 if v has no kept incoming blocks edge, else
///       1 + max(layer(u)) over kept blocks edges u → v; remove v from remaining
/// Within a layer, `order` is the position after sorting by the sort key: open issues first
/// (by rank, number), then closed ghosts (by rank, number), then missing ids (by id).
/// Only open nodes can be on a cycle (ghosts have no incoming edges), so the cut always lands on an
/// open issue.
///
/// `ready` is `!isBlocked(issue, in: state)` for open nodes (a missing blocker blocks, D5).
/// Counts come from `unblockCounts(of:in:)`. `bottleneck` is the open node with the greatest
/// `transitiveUnblocks` (> 0), ties broken by the sort key; nil when the greatest is 0.
///
/// An empty state gives an empty model (no nodes, no edges, layerCount 0, readyCount 0, bottleneck nil).
public func graph(_ state: BoardState) -> GraphModel {
    fatalError("task 018")
}

/// How many open issues on this board would be set free by finishing `issueID`.
///
///   finished = ids of every issue on the board that is not open, plus issueID
///   freed = []
///   repeat:
///     new = open issues w on the board, w.id not in finished, with isBlocked(w, in: state) true
///           and every id in w.blockedBy contained in finished
///     if new is empty: stop
///     freed += new; finished += ids of new
///   direct = size of the first `new`; transitive = freed.count
///
/// "isBlocked true" keeps issues that are already ready out of the count; "every blocker in
/// finished" means a missing blocker (never in finished) keeps its issue out, as `isBlocked` does.
/// Returns `.zero` when `issueID` is not an open issue on the board. Terminates on any graph,
/// cycles included, because `finished` only grows.
public func unblockCounts(of issueID: String, in state: BoardState) -> UnblockCounts {
    fatalError("task 018")
}

/// Open issues that are not blocked, sorted by priority rank then number (as `columns` sorts).
public func readyFrontier(_ state: BoardState) -> [Issue] {
    fatalError("task 018")
}

/// "Finishing KEY frees N issues" ("1 issue" when N is 1). Used for nodes and for the headline.
public func freesSentence(key: String, count: Int) -> String {
    fatalError("task 018")
}

/// `freesSentence` for `model.bottleneck` with its `transitiveUnblocks`; nil when there is no bottleneck.
public func bottleneckHeadline(_ model: GraphModel) -> String? {
    fatalError("task 018")
}
