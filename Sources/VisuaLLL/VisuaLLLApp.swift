import SwiftUI
import AppKit
import LLLCore
import LLLClient

@main
struct VisuaLLLApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var workbench = Workbench(environment: ProcessInfo.processInfo.environment, home: NSHomeDirectory())
    @State private var selection: String?

    var body: some Scene {
        WindowGroup("visua-lll") {
            RootView(workbench: workbench, selection: $selection)
        }
        .defaultSize(width: 1280, height: 800)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandMenu("Boards") {
                Button("Refresh Boards") {
                    Task { await workbench.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
                Divider()
                ForEach(Array(workbench.sorted.prefix(9).enumerated()), id: \.element.id) { index, entry in
                    Button(entry.name) { selection = entry.id }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
            }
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

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(workbench: workbench, selection: $selection)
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
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            workbench.stopAll()
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let entry = workbench.sorted.first(where: { $0.id == selection }) {
            BoardView(entry: entry)
        } else if workbench.hasRefreshed && workbench.entries.isEmpty {
            ContentUnavailableView("No boards", systemImage: "rectangle.stack",
                                   description: Text("Log in with lll login, or start a board with lll new."))
        } else {
            ContentUnavailableView("Discovering boards…", systemImage: "rectangle.stack")
        }
    }

    private func onAppear() async {
        await workbench.refresh()
        if let snapshot = Snapshot.parse(CommandLine.arguments) {
            // Snapshot mode: show the full board (if there is one) and render the window.
            if let vis = workbench.sorted.first(where: { $0.ref.teamKey == "VIS" }) {
                selection = vis.id
            } else if selection == nil, let first = workbench.sorted.first {
                selection = first.id
            }
            Snapshot.run(path: snapshot.path, delay: snapshot.delay, workbench: workbench)
        } else {
            if selection == nil, let first = workbench.sorted.first {
                selection = first.id
            }
        }
    }
}
