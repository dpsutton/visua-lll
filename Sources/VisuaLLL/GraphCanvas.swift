import SwiftUI
import LLLCore
import LLLClient

/// The graph direction setting: "logjam" (the default) puts the layered roots
/// — the work that is blocking — on the RIGHT and everything waiting behind
/// them piles up to its left. "unlocks" is the mirror: roots on the left,
/// blocked work to their right.
enum GraphDirection {
    static let logjam = "logjam"
    static let unlocks = "unlocks"

    static func isLogjam(_ direction: String) -> Bool { direction != GraphDirection.unlocks }
}

/// The view-side drawing of a GraphModel: done/cancelled ghosts (and their edges)
/// removed, rows re-indexed over the drawn nodes, and the max layer recomputed
/// over the nodes that are actually drawn.
struct GraphDrawing {
    /// Drawn nodes in drawing order (by layer, then order within the layer).
    let nodes: [GraphNode]
    /// Edges with both endpoints drawn.
    let edges: [GraphEdge]
    /// The greatest layer among drawn nodes (0 when nothing is drawn).
    let maxLayer: Int
    /// maxLayer + 1; 0 when nothing is drawn.
    let columns: Int
    /// Taken from the row index over drawn nodes (0 when nothing is drawn).
    let rows: Int
    /// Node id → row index within its layer (re-indexed over drawn nodes).
    let rowOf: [String: Int]
    /// Greatest transitiveUnblocks among drawn open nodes (0 when none).
    let maxTransitive: Int

    init(nodes: [GraphNode], edges: [GraphEdge], maxLayer: Int, columns: Int, rows: Int,
         rowOf: [String: Int], maxTransitive: Int) {
        self.nodes = nodes
        self.edges = edges
        self.maxLayer = maxLayer
        self.columns = columns
        self.rows = rows
        self.rowOf = rowOf
        self.maxTransitive = maxTransitive
    }

    static func make(model: GraphModel) -> GraphDrawing {
        // Done/cancelled ghosts (kind .closed) are not drawn; missing ids stay —
        // they are real blockers.
        let nodes = model.nodes
            .filter { $0.kind != .closed }
            .sorted { ($0.layer, $0.order) < ($1.layer, $1.order) }
        let drawnIDs = Set(nodes.map(\.id))
        let edges = model.edges.filter { drawnIDs.contains($0.from) && drawnIDs.contains($0.to) }
        let maxLayer = nodes.map(\.layer).max() ?? 0
        let columns = nodes.isEmpty ? 0 : maxLayer + 1
        var rowOf: [String: Int] = [:]
        for layer in Set(nodes.map(\.layer)).sorted() {
            let inLayer = nodes.filter { $0.layer == layer }
                .sorted { $0.order < $1.order }
            for (index, node) in inLayer.enumerated() {
                rowOf[node.id] = index
            }
        }
        let rows = rowOf.values.max().map { $0 + 1 } ?? 0
        let maxTransitive = nodes
            .filter { $0.kind == .open }
            .map(\.transitiveUnblocks)
            .max() ?? 0
        return GraphDrawing(nodes: nodes, edges: edges, maxLayer: maxLayer, columns: columns,
                            rows: rows, rowOf: rowOf, maxTransitive: maxTransitive)
    }

    /// The column a node lives in: the mirror of x for the logjam direction
    /// (layer L goes to the column maxLayer - L), plain layer for the unlocks
    /// direction.
    func column(of node: GraphNode, direction: String) -> Int {
        GraphDirection.isLogjam(direction) ? maxLayer - node.layer : node.layer
    }

    /// Weight of a card's border and "frees N" tag: accent stroke 0.3 + 0.7 ×
    /// count / maxCount, nil when the card unblocks nothing (no boost).
    func weight(of node: GraphNode) -> Double? {
        guard node.transitiveUnblocks > 0, maxTransitive > 0 else { return nil }
        return 0.3 + 0.7 * Double(node.transitiveUnblocks) / Double(maxTransitive)
    }
}

/// Geometry for the graph: slot size, gaps, padding, and the visible rect of each node kind.
/// Geometry only — no logic.
struct GraphGeometry {
    // Left-to-right layout in the unlocks direction: a node's column is its layer,
    // its row is its order within the layer. The logjam direction mirrors x only.
    static let slotWidth: CGFloat = 240
    static let slotHeight: CGFloat = 56
    static let columnGap: CGFloat = 80
    static let rowGap: CGFloat = 14
    static let padding: CGFloat = 24
    /// Extra room reserved on the side where a same-layer edge bulges past the outermost column.
    static let edgeReserve: CGFloat = 64

    static let missingGhostDiameter: CGFloat = 24

    let direction: String
    let drawing: GraphDrawing

    init(direction: String, drawing: GraphDrawing) {
        self.direction = direction
        self.drawing = drawing
    }

    /// The x-inset on each side: in the unlocks direction a same-layer edge bulges
    /// past the rightmost column; in the logjam direction it bulges past the leftmost.
    private var leftInset: CGFloat {
        GraphDirection.isLogjam(direction) ? Self.padding + Self.edgeReserve : Self.padding
    }

    private var rightInset: CGFloat {
        GraphDirection.isLogjam(direction) ? Self.padding : Self.padding + Self.edgeReserve
    }

    /// Top-left origin and size of the slot a node lives in.
    func slot(for node: GraphNode) -> CGRect {
        let x = leftInset + CGFloat(drawing.column(of: node, direction: direction)) * (Self.slotWidth + Self.columnGap)
        let y = Self.padding + CGFloat(drawing.rowOf[node.id] ?? node.order) * (Self.slotHeight + Self.rowGap)
        return CGRect(x: x, y: y, width: Self.slotWidth, height: Self.slotHeight)
    }

    /// The rect of the thing actually drawn: open nodes fill their slot; missing
    /// ghosts are a 24 pt circle centred in the slot.
    func visibleRect(for node: GraphNode) -> CGRect {
        let slot = slot(for: node)
        switch node.kind {
        case .open:
            return slot
        case .missing:
            let d = Self.missingGhostDiameter
            return CGRect(x: slot.midX - d / 2, y: slot.midY - d / 2, width: d, height: d)
        case .closed:
            // Never drawn (dropped by GraphDrawing); fall back to the slot so
            // nothing crashes if a closed node slips past the filter.
            return slot
        }
    }

    func anchorRight(for node: GraphNode) -> CGPoint {
        let r = visibleRect(for: node)
        return CGPoint(x: r.maxX, y: r.midY)
    }

    func anchorLeft(for node: GraphNode) -> CGPoint {
        let r = visibleRect(for: node)
        return CGPoint(x: r.minX, y: r.midY)
    }

    /// Content size the whole graph occupies.
    func contentSize() -> CGSize {
        let width = leftInset
            + CGFloat(drawing.columns) * Self.slotWidth
            + CGFloat(max(0, drawing.columns - 1)) * Self.columnGap
            + rightInset
        let height = Self.padding * 2
            + CGFloat(drawing.rows) * Self.slotHeight
            + CGFloat(max(0, drawing.rows - 1)) * Self.rowGap
        return CGSize(width: width, height: height)
    }
}

/// A board's open work drawn as a layered DAG: blocked_by edges (A → B: B waits for A),
/// parent edges in a lighter style, the ready frontier marked and a capsule count per node.
/// Views only: every fact comes from GraphModel, never from issues.
struct GraphCanvas: View {
    let model: GraphModel
    let state: BoardState
    var onSelect: (String) -> Void = { _ in }
    /// Resolved direction: "logjam" (default) places roots on the right and waiters
    /// pile up to their left; "unlocks" is the left-to-right mirror.
    var direction: String = GraphDirection.logjam

    var body: some View {
        let drawing = GraphDrawing.make(model: model)
        if drawing.nodes.isEmpty {
            Text("No open work on this board.")
                .font(.callout)
                .foregroundStyle(Palette.muted)
                .padding(24)
        } else {
            let geometry = GraphGeometry(direction: direction, drawing: drawing)
            let content = geometry.contentSize()
            VStack(alignment: .leading, spacing: 12) {
                headlineRow(model)
                ScrollView([.horizontal, .vertical]) {
                    ZStack(alignment: .topLeading) {
                        edgesCanvas(drawing, geometry, content)
                        ForEach(drawing.nodes, id: \.id) { node in
                            nodeView(drawing, geometry, node)
                                .offset(x: geometry.visibleRect(for: node).minX,
                                         y: geometry.visibleRect(for: node).minY)
                        }
                    }
                    .frame(width: content.width, height: content.height)
                }
            }
        }
    }

    // MARK: - headline

    private func headlineRow(_ model: GraphModel) -> some View {
        let logjam = GraphDirection.isLogjam(direction)
        return HStack(spacing: 12) {
            Circle()
                .fill(Palette.accent)
                .frame(width: 7, height: 7)
            Text("\(model.readyCount) ready")
                .font(.callout)
                .foregroundStyle(Palette.text)
            if let headline = bottleneckHeadline(model) {
                Text("·")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
                Text(headline)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Palette.text)
            }
            Spacer()
            Text(logjam ? "→ waits on   ┄ parent   ● ready"
                        : "→ unlocks   ┄ parent   ● ready")
                .font(.caption)
                .foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    // MARK: - edges

    private func edgesCanvas(_ drawing: GraphDrawing, _ geometry: GraphGeometry, _ content: CGSize) -> some View {
        Canvas { context, _ in
            let nodesByID = Dictionary(uniqueKeysWithValues: drawing.nodes.map { ($0.id, $0) })
            let ordered = drawing.edges.filter { $0.kind == .parent }
                + drawing.edges.filter { $0.kind == .blocks }
            for edge in ordered {
                guard let fromNode = nodesByID[edge.from],
                      let toNode = nodesByID[edge.to] else { continue }
                drawEdge(&context, edge: edge, from: fromNode, to: toNode, geometry: geometry, direction: direction)
            }
        }
        .frame(width: content.width, height: content.height)
    }

    private func drawEdge(_ context: inout GraphicsContext, edge: GraphEdge,
                          from: GraphNode, to: GraphNode, geometry: GraphGeometry, direction: String) {
        let logjam = GraphDirection.isLogjam(direction)

        let isParent = edge.kind == .parent
        let color: Color
        let lineWidth: CGFloat
        let dash: [CGFloat]
        let arrowSize: CGFloat
        if edge.cycle {
            color = .red.opacity(0.7); lineWidth = 1.5; dash = [2, 3]; arrowSize = isParent ? 4 : 6
        } else if isParent {
            color = .white.opacity(0.22); lineWidth = 1; dash = [4, 4]; arrowSize = 4
        } else {
            color = Palette.muted.opacity(0.75); lineWidth = 1.5; dash = []; arrowSize = 6
        }

        var path = Path()
        var tip: CGPoint
        var pointingLeft = false
        if from.layer == to.layer {
            // Same-layer edge: a U beside both nodes, ending at the target's side
            // edge. In the logjam direction the U bulges to the left of both nodes.
            // Both directions always point right — the U bulges toward the target's left edge
            // in logjam and toward the target's right edge in unlocks, tip filled at the target.
            let fromPoint = logjam ? geometry.anchorLeft(for: from) : geometry.anchorRight(for: from)
            let toPoint = logjam ? geometry.anchorLeft(for: to) : geometry.anchorRight(for: to)
            path.move(to: fromPoint)
            path.addCurve(to: toPoint,
                          control1: CGPoint(x: logjam ? fromPoint.x - 40 : fromPoint.x + 40, y: fromPoint.y),
                          control2: CGPoint(x: logjam ? toPoint.x - 40 : toPoint.x + 40, y: toPoint.y))
            tip = toPoint
            pointingLeft = false
        } else {
            // Different layers: the edge is drawn from the visually-left node (the one
            // waiting) to the visually-right node (the one blocking), so the arrowhead always
            // sits at the right-hand end of the edge — logjam draws blocked (left) → blocker
            // (right), unlocks keeps blocker (left) → blocked (right). The model's edge
            // direction (from = blocker, to = blocked) is untouched.
            let (leftNode, rightNode) = logjam
                ? (from.layer > to.layer ? (from, to) : (to, from))
                : (from.layer < to.layer ? (from, to) : (to, from))
            let fromPoint = geometry.anchorRight(for: leftNode)
            let toPoint = geometry.anchorLeft(for: rightNode)
            let dx = toPoint.x - fromPoint.x
            path.move(to: fromPoint)
            path.addCurve(to: toPoint,
                          control1: CGPoint(x: fromPoint.x + dx / 2, y: fromPoint.y),
                          control2: CGPoint(x: toPoint.x - dx / 2, y: toPoint.y))
            tip = toPoint
            pointingLeft = false
        }
        context.stroke(path, with: .color(color),
                       style: StrokeStyle(lineWidth: lineWidth, dash: dash))
        context.fill(arrowhead(tip: tip, pointingLeft: pointingLeft, size: arrowSize),
                     with: .color(color))
    }

    private func arrowhead(tip: CGPoint, pointingLeft: Bool, size: CGFloat) -> Path {
        var path = Path()
        let half = size * 0.75
        let height = size * 1.4
        if pointingLeft {
            path.move(to: tip)
            path.addLine(to: CGPoint(x: tip.x + height, y: tip.y - half))
            path.addLine(to: CGPoint(x: tip.x + height, y: tip.y + half))
        } else {
            path.move(to: tip)
            path.addLine(to: CGPoint(x: tip.x - height, y: tip.y - half))
            path.addLine(to: CGPoint(x: tip.x - height, y: tip.y + half))
        }
        path.closeSubpath()
        return path
    }

    // MARK: - nodes

    @ViewBuilder
    private func nodeView(_ drawing: GraphDrawing, _ geometry: GraphGeometry, _ node: GraphNode) -> some View {
        switch node.kind {
        case .open:
            openNode(drawing, geometry, node)
        case .missing:
            missingGhost(node)
        case .closed:
            EmptyView()
        }
    }

    private func openNode(_ drawing: GraphDrawing, _ geometry: GraphGeometry, _ node: GraphNode) -> some View {
        let issue = state.issues[node.id]
        let title = issue?.title ?? ""
        let isBottleneck = model.bottleneck?.id == node.id
        let leverage = 0.03 * Double(min(node.transitiveUnblocks, 5))
        let weight = drawing.weight(of: node)

        let background = RoundedRectangle(cornerRadius: 9)
            .fill(Palette.panel)
            .overlay(RoundedRectangle(cornerRadius: 9).fill(Palette.accent.opacity(leverage)))
        let stroke: AnyView
        if isBottleneck {
            stroke = AnyView(RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.accent, lineWidth: 2))
        } else if let w = weight {
            stroke = AnyView(RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.accent.opacity(w), lineWidth: 1.5))
        } else {
            stroke = AnyView(RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.line, lineWidth: 1))
        }

        return Button(action: { onSelect(node.key) }) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    if node.ready {
                        Circle()
                            .fill(Palette.accent)
                            .frame(width: 6, height: 6)
                    } else {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.orange)
                            .help("Blocked")
                    }
                    if let issue, graphNeedsDirector(issue) {
                        GraphDirectorHand()
                    }
                    Text(node.key)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    if node.transitiveUnblocks > 0, let w = weight {
                        Text("frees \(node.transitiveUnblocks)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Palette.accent.opacity(0.14 + 0.20 * w), in: Capsule())
                            .help(freesSentence(key: node.key, count: node.transitiveUnblocks))
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(title)
                        .font(.caption)
                        .foregroundStyle(Palette.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let issue, let claim = issue.claim {
                        GraphClaimCapsule(claim: claim)
                    }
                }
            }
            .padding(10)
            .frame(width: GraphGeometry.slotWidth, height: GraphGeometry.slotHeight)
            .background(background)
            .overlay(stroke)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private func missingGhost(_ node: GraphNode) -> some View {
        ZStack {
            Circle()
                .stroke(Palette.line, lineWidth: 1)
                .frame(width: GraphGeometry.missingGhostDiameter,
                       height: GraphGeometry.missingGhostDiameter)
            Text("?")
                .font(.caption2)
                .foregroundStyle(Palette.muted)
        }
        .help("Not on this board: \(node.id)")
    }
}
