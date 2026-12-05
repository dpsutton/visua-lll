import SwiftUI
import AppKit
import LLLCore

@main
struct VisuaLLLApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup("visua-lll") {
            NavigationSplitView {
                List {
                    Text("No boards yet")
                        .foregroundStyle(.secondary)
                }
                .listStyle(.sidebar)
            } detail: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("visua-lll")
                        .font(.largeTitle.bold())
                    Text("lll \(LLLCoreInfo.targetLLLVersion)")
                        .foregroundStyle(.secondary)
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
