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

// MARK: - internal helpers

/// Comparable sort key of a node, as described in `graph`'s comments.
private struct NodeSortKey: Comparable {
    let kindRank: Int   // 0 = .open, 1 = .closed, 2 = .missing
    let priorityRank: Int
    let number: Int
    let id: String

    static func < (a: NodeSortKey, b: NodeSortKey) -> Bool {
        if a.kindRank != b.kindRank { return a.kindRank < b.kindRank }
        if a.kindRank == 2 { return a.id < b.id }
        if a.priorityRank != b.priorityRank { return a.priorityRank < b.priorityRank }
        return a.number < b.number
    }
}

/// An issue-less node seed (a ghost) or a board issue, used while building the model.
private struct NodeSeed {
    let id: String
    let key: String
    let kind: GraphNodeKind
    let priority: Int   // board issues only; 0 for .missing
    let number: Int     // board issues only; 0 for .missing

    func sortKey() -> NodeSortKey {
        switch kind {
        case .open:    return NodeSortKey(kindRank: 0, priorityRank: priorityRank(priority), number: number, id: id)
        case .closed:  return NodeSortKey(kindRank: 1, priorityRank: priorityRank(priority), number: number, id: id)
        case .missing: return NodeSortKey(kindRank: 2, priorityRank: 0, number: 0, id: id)
        }
    }
}

private func buildSeeds(state: BoardState) -> [NodeSeed] {
    let open = state.issues.values.filter { $0.state.isOpen }
    let openIDs = Set(open.map(\.id))

    // Ghosts: ids an open issue names in blockedBy or parent that are not open issues on the board.
    var ghostIDs = Set<String>()
    for w in open {
        for a in Set(w.blockedBy) {
            if a != w.id && !openIDs.contains(a) { ghostIDs.insert(a) }
        }
        let parent = w.parent
        if !parent.isEmpty && parent != w.id && !openIDs.contains(parent) { ghostIDs.insert(parent) }
    }

    var seeds = open.map { issue in
        NodeSeed(id: issue.id, key: issue.key, kind: .open, priority: issue.priority, number: issue.number)
    }
    for id in ghostIDs {
        if let issue = state.issues[id] {
            seeds.append(NodeSeed(id: id, key: issue.key, kind: .closed,
                                  priority: issue.priority, number: issue.number))
        } else {
            seeds.append(NodeSeed(id: id, key: "", kind: .missing, priority: 0, number: 0))
        }
    }
    seeds.sort(by: { $0.sortKey() < $1.sortKey() })
    return seeds
}

private func buildRawEdges(open: [Issue]) -> [GraphEdge] {
    var edges: [GraphEdge] = []
    var seen = Set<GraphEdge>()
    for w in open {
        // Dedupe blockers with a Set per issue; skip self references.
        for a in Set(w.blockedBy).sorted() {
            if a == w.id { continue }
            let edge = GraphEdge(from: a, to: w.id, kind: .blocks)
            if seen.insert(edge).inserted { edges.append(edge) }
        }
        let parent = w.parent
        if !parent.isEmpty && parent != w.id {
            let edge = GraphEdge(from: parent, to: w.id, kind: .parent)
            if seen.insert(edge).inserted { edges.append(edge) }
        }
    }
    return edges
}

/// Kahn's algorithm with cycle cuts over kept `blocks` edges. Returns the layer of every node and
/// the set of blocks edges cut to break cycles.
private func assignLayers(seeds: [NodeSeed], blocks: [GraphEdge]) -> (layers: [String: Int], cycles: Set<GraphEdge>) {
    var remaining = Set(seeds.map(\.id))
    var cycles = Set<GraphEdge>()
    var layers: [String: Int] = [:]
    let sortKeys: [String: NodeSortKey] = Dictionary(uniqueKeysWithValues: seeds.map { ($0.id, $0.sortKey()) })

    func kept(_ e: GraphEdge) -> Bool { !cycles.contains(e) }

    while !remaining.isEmpty {
        var sources = remaining.filter { v in
            !blocks.contains { e in e.to == v && kept(e) && remaining.contains(e.from) }
        }
        if sources.isEmpty {
            // Every remaining node is on or behind a cycle: cut at the smallest sort key.
            let v = remaining.min(by: { sortKeys[$0]! < sortKeys[$1]! })!
            for e in blocks where e.to == v && remaining.contains(e.from) {
                cycles.insert(e)
            }
            sources = [v]
        }
        for v in sources {
            let incoming = blocks.filter { e in e.to == v && kept(e) && layers[e.from] != nil }
            layers[v] = incoming.isEmpty ? 0 : 1 + incoming.map { layers[$0.from]! }.max()!
            remaining.remove(v)
        }
    }
    return (layers, cycles)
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
    let open = state.issues.values.filter { $0.state.isOpen }.sorted(by: byRankThenNumber)
    let seeds = buildSeeds(state: state)
    let rawEdges = buildRawEdges(open: open)
    let blocksEdges = rawEdges.filter { $0.kind == .blocks }

    let (layers, cycles) = assignLayers(seeds: seeds, blocks: blocksEdges)

    let edges = rawEdges.map { e in
        GraphEdge(from: e.from, to: e.to, kind: e.kind,
                  cycle: e.kind == .blocks && cycles.contains(e))
    }

    let sortKeys: [String: NodeSortKey] = Dictionary(uniqueKeysWithValues: seeds.map { ($0.id, $0.sortKey()) })

    // Order within layers: sort each layer by the sort key, then number by position.
    var byLayer: [Int: [NodeSeed]] = [:]
    for s in seeds { byLayer[layers[s.id]!, default: []].append(s) }
    let layerCount = byLayer.keys.max().map { $0 + 1 } ?? 0

    // Initial order within each layer: today's sort key.
    var ordered: [Int: [String]] = [:]
    for layer in 0..<layerCount {
        let sorted = (byLayer[layer] ?? []).sorted(by: { sortKeys[$0.id]! < sortKeys[$1.id]! })
        ordered[layer] = sorted.map(\.id)
    }

    // Cycle-cut blocks edges are ignored for ordering, as for layering.
    let keptBlocks = blocksEdges.filter { !cycles.contains($0) }

    func neighbours(of id: String, in layer: Int) -> [String] {
        var out: [String] = []
        for e in keptBlocks {
            if e.to == id && layers[e.from] == layer { out.append(e.from) }
            else if e.from == id && layers[e.to] == layer { out.append(e.to) }
        }
        return out
    }

    // One barycenter sweep. For every layer in the sweep's direction, each node's barycenter is the
    // mean order of its neighbours in the reference layer (blocks edges only); a node with no
    // neighbours there keeps its current position value. Layers are reordered by (barycenter,
    // previous order) and renumbered 0...n-1.
    func barycenterSweep(forward: Bool) {
        let layerRange: [Int] = forward ? (layerCount > 1 ? Array(1..<layerCount) : [])
                                        : (layerCount > 0 ? Array((0..<layerCount).reversed()) : [])
        for layer in layerRange {
            let current = ordered[layer] ?? []
            if current.isEmpty { continue }
            let prevOrder: [String: Int] = Dictionary(uniqueKeysWithValues: current.enumerated().map { ($0.element, $0.offset) })
            let refLayer = forward ? layer - 1 : layer + 1
            let refOrder: [String: Int] = Dictionary(uniqueKeysWithValues: (ordered[refLayer] ?? []).enumerated().map { ($0.element, $0.offset) })
            let scored = current.map { id -> (id: String, b: Double, prev: Int) in
                let b: Double
                let cur = prevOrder[id] ?? 0
                let neigh = neighbours(of: id, in: refLayer)
                if neigh.isEmpty {
                    b = Double(cur)
                } else {
                    b = neigh.map { Double(refOrder[$0] ?? 0) }.reduce(0, +) / Double(neigh.count)
                }
                return (id, b, cur)
            }
            let sorted = scored.sorted { ($0.b, $0.prev) < ($1.b, $1.prev) }
            ordered[layer] = sorted.map(\.id)
        }
    }

    // 4 sweeps (layer 1 -> max, then max-1 -> 0), twice.
    for _ in 0..<2 {
        barycenterSweep(forward: true)
        barycenterSweep(forward: false)
    }

    let seedById: [String: NodeSeed] = Dictionary(uniqueKeysWithValues: seeds.map { ($0.id, $0) })

    var nodes: [GraphNode] = []
    for layer in 0..<layerCount {
        for (i, id) in (ordered[layer] ?? []).enumerated() {
            let seed = seedById[id]!
            let issue = state.issues[seed.id]
            let isOpenNode = seed.kind == .open
            let ready = isOpenNode && !isBlocked(issue!, in: state)
            let counts = isOpenNode ? unblockCounts(of: seed.id, in: state) : .zero
            nodes.append(GraphNode(id: seed.id, key: seed.key, kind: seed.kind, layer: layer, order: i,
                                   ready: ready, directUnblocks: counts.direct, transitiveUnblocks: counts.transitive))
        }
    }

    // Bottleneck: greatest transitive (> 0), ties broken by the sort key; nil otherwise.
    let openNodes = nodes.filter { $0.kind == .open }
    let maxTransitive = openNodes.map(\.transitiveUnblocks).max() ?? 0
    let bottleneck = openNodes
        .filter { $0.transitiveUnblocks == maxTransitive }
        .min(by: { sortKeys[$0.id]! < sortKeys[$1.id]! })
        .flatMap { maxTransitive > 0 ? $0 : nil }

    let readyCount = nodes.filter { $0.kind == .open && $0.ready }.count
    return GraphModel(nodes: nodes, edges: edges, layerCount: layerCount,
                      readyCount: readyCount, bottleneck: bottleneck)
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
    guard let issue = state.issues[issueID], issue.state.isOpen else { return .zero }

    var finished = Set(state.issues.values.filter { !$0.state.isOpen }.map(\.id))
    finished.insert(issueID)
    var freed: [String] = []
    var direct: Int? = nil

    while true {
        let new = state.issues.values.filter { w in
            w.state.isOpen && !finished.contains(w.id) && isBlocked(w, in: state)
                && Set(w.blockedBy).isSubset(of: finished)
        }.map(\.id)
        if new.isEmpty { break }
        if direct == nil { direct = new.count }
        freed.append(contentsOf: new)
        finished.formUnion(new)
    }
    return UnblockCounts(direct: direct ?? 0, transitive: freed.count)
}

/// Open issues that are not blocked, sorted by priority rank then number (as `columns` sorts).
public func readyFrontier(_ state: BoardState) -> [Issue] {
    state.issues.values
        .filter { $0.state.isOpen && !isBlocked($0, in: state) }
        .sorted(by: byRankThenNumber)
}

/// "Finishing KEY frees N issues" ("1 issue" when N is 1). Used for nodes and for the headline.
public func freesSentence(key: String, count: Int) -> String {
    "Finishing \(key) frees \(count) issue\(count == 1 ? "" : "s")"
}

/// `freesSentence` for `model.bottleneck` with its `transitiveUnblocks`; nil when there is no bottleneck.
public func bottleneckHeadline(_ model: GraphModel) -> String? {
    guard let bottleneck = model.bottleneck else { return nil }
    return freesSentence(key: bottleneck.key, count: bottleneck.transitiveUnblocks)
}
