import SwiftUI
import LLLCore
import LLLClient

/// Geometry for the graph: slot size, gaps, padding, and the visible rect of each node kind.
/// Geometry only — no logic.
struct GraphGeometry {
    // Left-to-right layout: a node's column is its layer, its row is its order within the layer.
    static let slotWidth: CGFloat = 240
    static let slotHeight: CGFloat = 56
    static let columnGap: CGFloat = 80
    static let rowGap: CGFloat = 14
    static let padding: CGFloat = 24
    /// Extra room on the right so a same-layer edge can bulge past the last column.
    static let rightPadding: CGFloat = 64

    static let closedGhostWidth: CGFloat = 140
    static let closedGhostHeight: CGFloat = 32
    static let missingGhostDiameter: CGFloat = 24

    /// Top-left origin and size of the slot a node lives in.
    func slot(for node: GraphNode) -> CGRect {
        let x = Self.padding + CGFloat(node.layer) * (Self.slotWidth + Self.columnGap)
        let y = Self.padding + CGFloat(node.order) * (Self.slotHeight + Self.rowGap)
        return CGRect(x: x, y: y, width: Self.slotWidth, height: Self.slotHeight)
    }

    /// The rect of the thing actually drawn: open nodes fill their slot; closed ghosts are
    /// 140 x 32 centred in the slot; missing ghosts are a 24 pt circle centred in the slot.
    func visibleRect(for node: GraphNode) -> CGRect {
        let slot = slot(for: node)
        switch node.kind {
        case .open:
            return slot
        case .closed:
            return CGRect(x: slot.midX - Self.closedGhostWidth / 2,
                          y: slot.midY - Self.closedGhostHeight / 2,
                          width: Self.closedGhostWidth,
                          height: Self.closedGhostHeight)
        case .missing:
            let d = Self.missingGhostDiameter
            return CGRect(x: slot.midX - d / 2, y: slot.midY - d / 2, width: d, height: d)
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
    func contentSize(for model: GraphModel) -> CGSize {
        var perLayerMax: [Int: Int] = [:]
        for node in model.nodes { perLayerMax[node.layer, default: 0] += 1 }
        let columns = model.layerCount
        let rows = perLayerMax.values.max() ?? 0
        let width = Self.padding * 2
            + CGFloat(columns) * Self.slotWidth
            + CGFloat(max(0, columns - 1)) * Self.columnGap
            + Self.rightPadding
        let height = Self.padding * 2
            + CGFloat(rows) * Self.slotHeight
            + CGFloat(max(0, rows - 1)) * Self.rowGap
        return CGSize(width: width, height: height)
    }
}

/// A board's open work drawn as a layered DAG: blocked_by edges (A → B: B waits for A),
/// parent edges in a lighter style, the ready frontier marked and a capsule count per node.
/// Views only: every fact comes from GraphModel, never from issues.
struct GraphView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }

    private var state: BoardState { entry.session.state }
    private let geometry = GraphGeometry()

    var body: some View {
        let model = graph(state)
        if model.nodes.isEmpty {
            Text("No open work on this board.")
                .font(.callout)
                .foregroundStyle(Palette.muted)
                .padding(24)
        } else {
            let content = geometry.contentSize(for: model)
            VStack(alignment: .leading, spacing: 12) {
                headlineRow(model)
                ScrollView([.horizontal, .vertical]) {
                    ZStack(alignment: .topLeading) {
                        edgesCanvas(model, content)
                        ForEach(model.nodes, id: \.id) { node in
                            nodeView(model, node)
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
        HStack(spacing: 12) {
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
            Text("— blocks   ┄ parent   ● ready")
                .font(.caption)
                .foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    // MARK: - edges

    private func edgesCanvas(_ model: GraphModel, _ content: CGSize) -> some View {
        Canvas { context, _ in
            let nodesByID = Dictionary(uniqueKeysWithValues: model.nodes.map { ($0.id, $0) })
            let ordered = model.edges.filter { $0.kind == .parent }
                + model.edges.filter { $0.kind == .blocks }
            for edge in ordered {
                guard let fromNode = nodesByID[edge.from],
                      let toNode = nodesByID[edge.to] else { continue }
                drawEdge(&context, edge: edge, from: fromNode, to: toNode)
            }
        }
        .frame(width: content.width, height: content.height)
    }

    private func drawEdge(_ context: inout GraphicsContext, edge: GraphEdge,
                          from: GraphNode, to: GraphNode) {
        let fromPoint = geometry.anchorRight(for: from)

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
            // Same-layer edge: a U to the right of both nodes, ending at the right edge of the target.
            let toPoint = geometry.anchorRight(for: to)
            path.move(to: fromPoint)
            path.addCurve(to: toPoint,
                          control1: CGPoint(x: fromPoint.x + 40, y: fromPoint.y),
                          control2: CGPoint(x: toPoint.x + 40, y: toPoint.y))
            tip = toPoint
            pointingLeft = true
        } else {
            // Left-to-right: leave the source's right edge, enter the target's left edge.
            let toPoint = geometry.anchorLeft(for: to)
            let dx = toPoint.x - fromPoint.x
            path.move(to: fromPoint)
            path.addCurve(to: toPoint,
                          control1: CGPoint(x: fromPoint.x + dx / 2, y: fromPoint.y),
                          control2: CGPoint(x: toPoint.x - dx / 2, y: toPoint.y))
            tip = toPoint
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
    private func nodeView(_ model: GraphModel, _ node: GraphNode) -> some View {
        switch node.kind {
        case .open:
            openNode(model, node)
        case .closed:
            closedGhost(node)
        case .missing:
            missingGhost(node)
        }
    }

    private func openNode(_ model: GraphModel, _ node: GraphNode) -> some View {
        let title = state.issues[node.id]?.title ?? ""
        let isBottleneck = model.bottleneck?.id == node.id
        let leverage = 0.03 * Double(min(node.transitiveUnblocks, 5))

        let background = RoundedRectangle(cornerRadius: 9)
            .fill(Palette.panel)
            .overlay(RoundedRectangle(cornerRadius: 9).fill(Palette.accent.opacity(leverage)))
        let stroke = RoundedRectangle(cornerRadius: 9)
            .strokeBorder(isBottleneck ? Palette.accent : Palette.line,
                          lineWidth: isBottleneck ? 2 : 1)

        return Button(action: { onSelect(node.key) }) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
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
                    Text(node.key)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    if node.transitiveUnblocks > 0 {
                        Text("frees \(node.transitiveUnblocks)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Palette.accent.opacity(0.16), in: Capsule())
                            .help(freesSentence(key: node.key, count: node.transitiveUnblocks))
                    }
                }
                Text(title)
                    .font(.caption)
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .truncationMode(.tail)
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

    private func closedGhost(_ node: GraphNode) -> some View {
        let stateWord = state.issues[node.id]?.state.rawValue ?? "done"
        return Button(action: { onSelect(node.key) }) {
            HStack(spacing: 4) {
                Text(node.key)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.muted)
                Text(stateWord)
                    .font(.caption2)
                    .foregroundStyle(Palette.muted)
            }
            .frame(width: GraphGeometry.closedGhostWidth,
                   height: GraphGeometry.closedGhostHeight)
            .background(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line, lineWidth: 1))
            .opacity(0.55)
        }
        .buttonStyle(.plain)
        .help(node.key)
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
