import SwiftUI
import AppKit
import LLLCore
import LLLClient

@main
struct VisuaLLLApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var workbench = Workbench(environment: ProcessInfo.processInfo.environment, home: NSHomeDirectory())
    @State private var selection: String?
    @State private var mode: Mode = .board
    @State private var showingAdd = false
    @State private var searchTick = 0
    @State private var boardStepValue = 0
    @State private var boardStepTick = 0
    @AppStorage("graphDirection") private var graphDirection = GraphDirection.logjam

    var body: some Scene {
        WindowGroup("visua-lll") {
            RootView(workbench: workbench, selection: $selection, mode: $mode, showingAdd: $showingAdd,
                     searchTick: searchTick, boardStepValue: boardStepValue, boardStepTick: boardStepTick)
        }
        .defaultSize(width: 1280, height: 800)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandMenu("Boards") {
                Button("Add Board…") { showingAdd = true }
                    .keyboardShortcut("n", modifiers: .command)
                Divider()
                Button("Refresh Boards") {
                    Task { await workbench.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
                Divider()
                Button("Previous Board") { boardStepValue = -1; boardStepTick += 1 }
                    .keyboardShortcut(.upArrow, modifiers: .command)
                Button("Next Board") { boardStepValue = 1; boardStepTick += 1 }
                    .keyboardShortcut(.downArrow, modifiers: .command)
                Divider()
                ForEach(Array(workbench.sorted.prefix(9).enumerated()), id: \.element.id) { index, entry in
                    Button(entry.name) { selection = entry.id }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
            }
            CommandMenu("Search") {
                Button("Search") { searchTick += 1 }
                    .keyboardShortcut("k", modifiers: .command)
            }
            CommandMenu("View") {
                Button("Board") { mode = .board }
                    .keyboardShortcut(KeyEquivalent(Character("1")), modifiers: [.option, .command])
                Button("Attention") { mode = .attention }
                    .keyboardShortcut(KeyEquivalent(Character("2")), modifiers: [.option, .command])
                Button("Activity") { mode = .activity }
                    .keyboardShortcut(KeyEquivalent(Character("3")), modifiers: [.option, .command])
                Button("Graph") { mode = .graph }
                    .keyboardShortcut(KeyEquivalent(Character("4")), modifiers: [.option, .command])
                Divider()
                Button("Graph Direction") {
                    graphDirection = graphDirection == GraphDirection.logjam
                        ? GraphDirection.unlocks
                        : GraphDirection.logjam
                }
            }
        }
        Settings {
            SettingsView(workbench: workbench)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}

struct RootView: View {
    let workbench: Workbench
    @Binding var selection: String?
    @Binding var mode: Mode
    @Binding var showingAdd: Bool
    let searchTick: Int
    let boardStepValue: Int
    let boardStepTick: Int

    @State private var selectedIssueKey: String?
    @State private var detailModel: IssueDetailModel?
    @State private var skipSelectionReset = false
    @State private var snapshotHoldGraph = false
    @State private var showingSearch = false
    @State private var searchModel: SearchModel?
    @State private var searchText = ""
    @State private var selectedDoc: (slug: String, title: String)?
    @State private var snapshotGraphDirection: String? = nil

    @Environment(\.scenePhase) private var scenePhase

    // MARK: - derived values

    private var selectedEntry: Workbench.Entry? {
        workbench.sorted.first(where: { $0.id == selection })
    }

    private var detailIssueLastActivity: Date? {
        guard let entry = selectedEntry, let key = selectedIssueKey else { return nil }
        return entry.session.state.issues.values.first(where: { $0.key == key })?.lastActivity
    }

    /// Cheap per-board summary that changes when any board's cursor or connection changes.
    private var rulesSummary: String {
        workbench.sorted.map { entry in
            let state = entry.session.state
            return "\(entry.id)|\(state.lastCursor ?? "-")|\(connectionTag(state.connection))"
        }.joined(separator: ";")
    }

    private func connectionTag(_ connection: Connection) -> String {
        switch connection {
        case .connecting: return "connecting"
        case .live: return "live"
        case .reconnecting: return "reconnecting"
        case .offline: return "offline"
        case .needsLogin: return "needsLogin"
        }
    }

    private func selectIssue(_ key: String) {
        selectedIssueKey = key
    }

    private func closeDetail() {
        selectedIssueKey = nil
        selectedDoc = nil
    }

    private func closeSearch() {
        showingSearch = false
        searchModel = nil
        searchText = ""
    }

    private func openSearch(query: String, entry: Workbench.Entry? = nil) {
        guard let entry = entry ?? selectedEntry else { return }
        let model = SearchModel(client: entry.session.client)
        searchModel = model
        searchText = query
        showingSearch = true
        if !query.isEmpty {
            model.update(query: query)
        }
    }

    private func activateHit(_ hit: SearchHit) {
        closeSearch()
        selectedDoc = nil
        if hit.kind.lowercased() == "doc" {
            selectedIssueKey = nil
            selectedDoc = (hit.group, hit.title)
            return
        }
        selectedDoc = nil
        selectedIssueKey = hit.group
    }

    private func selectBoardStep(_ step: Int) {
        let boards = workbench.sorted
        guard !boards.isEmpty else { return }
        let index = boards.firstIndex(where: { $0.id == selection }) ?? 0
        let next = min(max(index + step, 0), boards.count - 1)
        guard boards[next].id != selection else { return }
        selection = boards[next].id
    }

    // MARK: - body

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(workbench: workbench, selection: $selection, showingAdd: $showingAdd)
                .frame(width: 264)
                .frame(maxHeight: .infinity)
            Palette.line
                .frame(width: 1)
                .frame(maxHeight: .infinity)
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.canvas)
        }
        .preferredColorScheme(.dark)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.canvas)
        .frame(minWidth: 1060, minHeight: 660)
        .onChange(of: searchTick) { _, _ in openSearch(query: "") }
        .onChange(of: boardStepTick) { _, _ in selectBoardStep(boardStepValue) }
        .overlay {
            if showingSearch, let model = searchModel, let entry = selectedEntry {
                SearchPanel(entry: entry, model: model, queryText: $searchText,
                            onClose: closeSearch, onActivate: activateHit)
            }
        }
        .task { await onAppear() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    workbench.retryStalled()
                    await workbench.refresh()
                }
            }
        }
        .onChange(of: workbench.totalWaiting, initial: true) { _, total in
            NSApp.dockTile.badgeLabel = total > 0 ? "\(total)" : nil
        }
        .onChange(of: rulesSummary) { _, _ in
            RuleActions.perform(workbench.evaluateRules(now: Date()))
        }
        .task {
            for await _ in workbench.ruleTicks() {
                RuleActions.perform(workbench.evaluateRules(now: Date()))
            }
        }
        .onChange(of: selection) { _, _ in
            if skipSelectionReset {
                skipSelectionReset = false
                return
            }
            showingAdd = false
            showingSearch = false
            searchModel = nil
            searchText = ""
            selectedIssueKey = nil
            selectedDoc = nil
            detailModel = nil
        }
        .onChange(of: detailIssueLastActivity) { _, _ in
            guard let model = detailModel, case .loaded = model.phase else { return }
            Task { await model.reload() }
        }
        .task(id: selectedIssueKey) {
            await showDetail()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            workbench.stopAll()
        }
    }

    // MARK: - detail area

    @ViewBuilder
    private var detail: some View {
        if showingAdd || (workbench.hasRefreshed && workbench.sorted.isEmpty) {
            WelcomeView(workbench: workbench, selection: $selection, showingAdd: $showingAdd)
        } else if let entry = selectedEntry {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    DetailHeader(entry: entry, mode: $mode)
                    ConnectionBanner(entry: entry)
                    modeContent(entry)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if selectedIssueKey != nil || selectedDoc != nil {
                    Palette.line
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                    if let doc = selectedDoc {
                        DocDetailPanel(entry: entry, slug: doc.slug, title: doc.title,
                                       onClose: closeDetail)
                            .frame(width: 420)
                            .frame(maxHeight: .infinity)
                    } else {
                        IssueDetailPanel(entry: entry, model: detailModel, onClose: closeDetail)
                            .frame(width: 420)
                            .frame(maxHeight: .infinity)
                    }
                }
            }
        } else {
            ContentUnavailableView("Discovering boards…", systemImage: "rectangle.stack")
        }
    }

    @ViewBuilder
    private func modeContent(_ entry: Workbench.Entry) -> some View {
        switch mode {
        case .board:
            BoardView(entry: entry, onSelect: selectIssue, snapshotHoldGraph: snapshotHoldGraph,
                      directionOverride: snapshotGraphDirection)
        case .attention:
            AttentionView(entry: entry, onSelect: selectIssue)
        case .activity:
            ActivityView(entry: entry, onSelect: selectIssue)
        case .graph:
            GraphView(entry: entry, onSelect: selectIssue, directionOverride: snapshotGraphDirection)
        }
    }

    // MARK: - startup

    private func onAppear() async {
        workbench.hooks.onActions = { RuleActions.perform($0) }
        await workbench.refresh()
        if let snapshot = Snapshot.parse(CommandLine.arguments) {
            snapshotHoldGraph = snapshot.holdGraph
            snapshotGraphDirection = snapshot.graphDirection
            // Snapshot mode: show the VIS board and apply the requested mode/issue.
            if let vis = workbench.sorted.first(where: { $0.ref.teamKey == "VIS" }) {
                skipSelectionReset = true
                selection = vis.id
                mode = snapshot.mode ?? .board
                if let key = snapshot.issueKey {
                    selectedIssueKey = key
                }
            } else if selection == nil, let first = workbench.sorted.first {
                selection = first.id
            }
            if snapshot.welcome {
                showingAdd = true
            }
            if let query = snapshot.searchQuery {
                if let target = workbench.sorted.first(where: { $0.ref.teamKey == "VIS" }) ?? selectedEntry {
                    openSearch(query: query, entry: target)
                }
            }
            Snapshot.run(path: snapshot.path, delay: snapshot.delay, workbench: workbench)
            return
        }
        if selection == nil, let first = workbench.sorted.first {
            selection = first.id
        }
    }

    // MARK: - detail panel task

    private func showDetail() async {
        guard let entry = selectedEntry, let key = selectedIssueKey else {
            detailModel = nil
            return
        }
        if detailModel == nil {
            detailModel = IssueDetailModel(client: entry.session.client)
        }
        await detailModel?.show(key: key)
    }
}
