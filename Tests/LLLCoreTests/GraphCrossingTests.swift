// Worker-written tests for task 024 (fewer edge crossings in the graph). One @Test per
// example row of tasks/024-fewer-crossings.md, plus the crossings-count helper.
import Foundation
import Testing
@testable import LLLCore

private func decode<T: Decodable>(_ json: String) -> T { try! LLLJSON.decode(T.self, from: Data(json.utf8)) }

private func snapshot(_ issues: [Issue]) -> BoardState {
    reduce(BoardState(), .snapshot(issues: issues, members: [], me: nil))
}

/// Crossings between adjacent layers: for each pair of blocks edges connecting layer L to
/// layer L+1, count the pairs whose order swaps between the two layers. Edges whose two
/// endpoints are not in adjacent layers (or are parent edges) are ignored.
private func adjacentLayerCrossings(_ model: GraphModel) -> Int {
    let byId = Dictionary(uniqueKeysWithValues: model.nodes.map { ($0.id, $0) })
    struct Span { let lowOrder: Int; let highOrder: Int }
    var groups: [Int: [Span]] = [:]
    for edge in model.edges where edge.kind == .blocks {
        guard let from = byId[edge.from], let to = byId[edge.to] else { continue }
        if abs(from.layer - to.layer) != 1 { continue }
        // "low" is the lower layer (closer to roots).
        let lowId = from.layer < to.layer ? edge.from : edge.to
        let highId = from.layer < to.layer ? edge.to : edge.from
        let lowLayer = min(from.layer, to.layer)
        groups[lowLayer, default: []].append(Span(lowOrder: lowId == from.id ? from.order : to.order,
                                                  highOrder: highId == to.id ? to.order : from.order))
    }
    var crossings = 0
    for spans in groups.values {
        for i in 0..<spans.count {
            for j in (i + 1)..<spans.count {
                let a = spans[i], b = spans[j]
                if (a.lowOrder < b.lowOrder && a.highOrder > b.highOrder)
                    || (a.lowOrder > b.lowOrder && a.highOrder < b.highOrder) {
                    crossings += 1
                }
            }
        }
    }
    return crossings
}

private func nodeById(_ model: GraphModel, _ id: String) -> GraphNode? {
    model.nodes.first { $0.id == id }
}

@Suite struct GraphCrossingTests {
    // Row 1: A, B in layer 0 (A before B by priority); C←B, D←A in layer 1 (C before D by priority).
    // Expected: layer 1 order becomes D, C (follows its blockers), layer 0 stays A, B: zero crossings.
    @Test func row1_followsBlockers() {
        let state = snapshot([
            decode(#"{"id":"a","key":"A","number":1,"state":"todo","priority":1}"#),
            decode(#"{"id":"b","key":"B","number":2,"state":"todo","priority":2}"#),
            decode(#"{"id":"c","key":"C","number":3,"state":"todo","priority":1,"blocked_by":["b"]}"#),
            decode(#"{"id":"d","key":"D","number":4,"state":"todo","priority":2,"blocked_by":["a"]}"#),
        ])
        let m = graph(state)
        #expect(m.layerCount == 2)
        let l0 = m.nodes.filter { $0.layer == 0 }.map(\.id)
        let l1 = m.nodes.filter { $0.layer == 1 }.map(\.id)
        #expect(l0 == ["a", "b"])        // layer 0 stays A, B
        #expect(l1 == ["d", "c"])        // layer 1 becomes D, C (follows its blockers)
        #expect(nodeById(m, "d")?.order == 0)
        #expect(nodeById(m, "c")?.order == 1)
        #expect(adjacentLayerCrossings(m) == 0)
    }

    // Row 2: A←X, B←Y with X, Y in layer 0 in order X, Y and A, B already in order A, B.
    // Expected: unchanged (already zero crossings).
    @Test func row2_alreadyOrdered() {
        let state = snapshot([
            decode(#"{"id":"x","key":"X","number":1,"state":"todo","priority":2}"#),
            decode(#"{"id":"y","key":"Y","number":2,"state":"todo","priority":2}"#),
            decode(#"{"id":"a","key":"A","number":3,"state":"todo","priority":1,"blocked_by":["x"]}"#),
            decode(#"{"id":"b","key":"B","number":4,"state":"todo","priority":2,"blocked_by":["y"]}"#),
        ])
        let m = graph(state)
        #expect(m.layerCount == 2)
        let l0 = m.nodes.filter { $0.layer == 0 }.map(\.id)
        let l1 = m.nodes.filter { $0.layer == 1 }.map(\.id)
        #expect(l0 == ["x", "y"])        // layer 0 unchanged
        #expect(l1 == ["a", "b"])        // layer 1 unchanged
        #expect(nodeById(m, "x")?.order == 0)
        #expect(nodeById(m, "y")?.order == 1)
        #expect(nodeById(m, "a")?.order == 0)
        #expect(nodeById(m, "b")?.order == 1)
        #expect(adjacentLayerCrossings(m) == 0)
    }

    // Row 3: any board with no edges — every order identical to today's.
    @Test func row3_noEdges() {
        let state = snapshot([
            decode(#"{"id":"a","key":"A","number":1,"state":"todo","priority":2}"#),
            decode(#"{"id":"b","key":"B","number":2,"state":"todo","priority":3}"#),
            decode(#"{"id":"c","key":"C","number":3,"state":"backlog","priority":1}"#),
        ])
        let m = graph(state)
        // priorities 3, 1, 2 -> rank order: C (p1), A (p2), B (p3); no edges, no ghosts
        #expect(m.layerCount == 1)
        #expect(m.nodes.map(\.id) == ["c", "a", "b"])
        #expect(m.nodes.map(\.order) == [0, 1, 2])
        #expect(adjacentLayerCrossings(m) == 0)
    }

    // Row 4: the FIX-12 demo shape: R(done)→A; B,C,D←A; E←B,C; F←C,D; G←E,F; H←G.
    // Expected: crossings counted over blocks edges between adjacent layers is 0.
    // Priorities are chosen so the initial (priority-sorted) order has crossings, which the
    // sweeps then repair.
    @Test func row4_fix12DemoShape() {
        let state = snapshot([
            decode(#"{"id":"r","key":"R","number":1,"state":"done","priority":2}"#),
            decode(#"{"id":"a","key":"A","number":2,"state":"todo","priority":3,"blocked_by":["r"]}"#),
            decode(#"{"id":"b","key":"B","number":3,"state":"todo","priority":1,"blocked_by":["a"]}"#),
            decode(#"{"id":"c","key":"C","number":4,"state":"todo","priority":2,"blocked_by":["a"]}"#),
            decode(#"{"id":"d","key":"D","number":5,"state":"todo","priority":3,"blocked_by":["a"]}"#),
            decode(#"{"id":"e","key":"E","number":6,"state":"todo","priority":2,"blocked_by":["b","c"]}"#),
            decode(#"{"id":"f","key":"F","number":7,"state":"todo","priority":1,"blocked_by":["c","d"]}"#),
            decode(#"{"id":"g","key":"G","number":8,"state":"todo","priority":2,"blocked_by":["e","f"]}"#),
            decode(#"{"id":"h","key":"H","number":9,"state":"todo","priority":2,"blocked_by":["g"]}"#),
        ])
        let m = graph(state)
        #expect(m.layerCount == 6)
        // layer 0 = R, layer 1 = A, layer 2 = B,C,D, layer 3 = E,F, layer 4 = G, layer 5 = H
        #expect(m.nodes.filter { $0.layer == 0 }.map(\.id) == ["r"])
        #expect(m.nodes.filter { $0.layer == 1 }.map(\.id) == ["a"])
        #expect(m.nodes.filter { $0.layer == 2 }.map(\.id).sorted() == ["b", "c", "d"])
        #expect(m.nodes.filter { $0.layer == 3 }.map(\.id).sorted() == ["e", "f"])
        #expect(m.nodes.filter { $0.layer == 4 }.map(\.id) == ["g"])
        #expect(m.nodes.filter { $0.layer == 5 }.map(\.id) == ["h"])
        #expect(adjacentLayerCrossings(m) == 0)
    }

    // Row 5: two-cycle A←B, B←A — does not crash; layers and cycle flags as today.
    @Test func row5_twoCycle() {
        let state = snapshot([
            decode(#"{"id":"a","key":"A","number":1,"state":"todo","priority":3,"blocked_by":["b"]}"#),
            decode(#"{"id":"b","key":"B","number":2,"state":"todo","priority":3,"blocked_by":["a"]}"#),
        ])
        let m = graph(state)
        #expect(m.layerCount == 2)
        #expect(nodeById(m, "a")?.layer == 0)
        #expect(nodeById(m, "b")?.layer == 1)
        let edges = Set(m.edges)
        #expect(edges == [
            GraphEdge(from: "a", to: "b", kind: .blocks, cycle: false),
            GraphEdge(from: "b", to: "a", kind: .blocks, cycle: true),
        ])
    }
}
