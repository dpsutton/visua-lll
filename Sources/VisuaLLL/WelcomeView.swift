import SwiftUI
import AppKit
import LLLCore
import LLLClient

/// The welcome screen: what the app found, and the two ways to add a board.
/// Shown when the sidebar has no boards (first run, or everything hidden) or when
/// the user opens Boards ▸ Add Board… from the menus, the sidebar or the snapshot flag.
struct WelcomeView: View {
    let workbench: Workbench
    @Binding var selection: String?
    @Binding var showingAdd: Bool

    enum StatusTone { case accent, orange }
    private struct StatusLine { let text: String; let tone: StatusTone }

    @State private var url = ""
    @State private var token = ""
    @State private var isAdding = false
    @State private var status: StatusLine?
    @State private var folderError: String?

    // MARK: - layout

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                titleBlock
                whatIFound
                folderCard
                serverCard
                addedSection
            }
            .frame(maxWidth: 620, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(32)
        }
        .background(Palette.canvas)
    }

    // MARK: - title

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(workbench.entries.isEmpty ? "Welcome to visua-lll" : "Add a board")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.text)
            Text("A window on your lll boards. Everything here comes from the lll command line; this app only shows it.")
                .font(.callout)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - what I found

    /// The default (machine-login) servers: not the remote ones added with a pasted token.
    private var defaultServers: [ServerBoards] {
        let remoteURLs = Set(workbench.config.servers.map(\.url))
        return workbench.servers.filter { !remoteURLs.contains($0.url) }
    }

    private var failedServers: [ServerBoards] {
        workbench.servers.filter { $0.failure != nil }
    }

    private var whatIFound: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("WHAT I FOUND")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(Palette.muted)
            VStack(alignment: .leading, spacing: 12) {
                lllRow
                serversRow
                boardsRow
            }
        }
    }

    private var lllRow: some View {
        HStack(alignment: .top, spacing: 10) {
            if let path = workbench.lllPath {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Palette.accent)
                Text("lll found at \(path)")
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.orange)
                Text(Plain.lllMissing)
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
    }

    private var serversRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                if defaultServers.count > 0 {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Palette.accent)
                    Text("\(defaultServers.count) server\(defaultServers.count == 1 ? "" : "s") this Mac is logged in to")
                        .font(.callout)
                        .foregroundStyle(Palette.text)
                } else {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(.orange)
                    Text("No lll login on this Mac yet")
                        .font(.callout)
                        .foregroundStyle(Palette.text)
                }
                Spacer()
            }
            ForEach(failedServers, id: \.url) { server in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(server.url)
                        .font(.caption.monospaced())
                        .foregroundStyle(Palette.muted)
                    Text("— \(server.failure?.diagnostic?.reason ?? "unreachable")")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                    Spacer()
                }
            }
        }
    }

    private var boardsRow: some View {
        HStack(alignment: .top, spacing: 10) {
            if workbench.entries.isEmpty {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.orange)
                Text("No boards yet")
                    .font(.callout)
                    .foregroundStyle(Palette.text)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Palette.accent)
                let hiddenCount = workbench.hidden.count
                Text("\(workbench.entries.count) board\(workbench.entries.count == 1 ? "" : "s")\(hiddenCount > 0 ? ", \(hiddenCount) hidden" : "")")
                    .font(.callout)
                    .foregroundStyle(Palette.text)
            }
            Spacer()
        }
    }

    // MARK: - add a board from a project folder

    private var folderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add a board from a project folder")
                .font(.headline)
                .foregroundStyle(Palette.text)
            Text("Pick a folder that uses lll (it has an .lll.toml). The board’s server and team come from lll config get in that folder.")
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            Button("Choose Folder…") { chooseFolder() }
                .buttonStyle(.borderedProminent)
                .tint(Palette.accent)
            if let folderError {
                Text(folderError)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.line, lineWidth: 1))
    }

    private func chooseFolder() {
        folderError = nil
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Add Board"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task {
            let r = await workbench.addFolder(url.path)
            switch r {
            case .success(let ref):
                selection = ref.id
                showingAdd = false
                folderError = nil
            case .failure(let failure):
                folderError = Plain.folderFailure(failure)
            }
        }
    }

    // MARK: - add a remote server

    private var serverCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add a remote server")
                .font(.headline)
                .foregroundStyle(Palette.text)
            VStack(alignment: .leading, spacing: 8) {
                TextField("https://lll.example.com", text: $url)
                    .textFieldStyle(.roundedBorder)
                SecureField("Paste the token", text: $token)
                    .textFieldStyle(.roundedBorder)
            }
            HStack(spacing: 10) {
                Button(isAdding ? "Adding…" : "Add Server") { addServer() }
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.accent)
                    .disabled(isAdding || url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || token.isEmpty)
                if isAdding {
                    ProgressView().controlSize(.small)
                }
            }
            if let status {
                Text(status.text)
                    .font(.caption)
                    .foregroundStyle(status.tone == .accent ? Palette.accent : .orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(Plain.tokenHint)
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.line, lineWidth: 1))
    }

    private func addServer() {
        let typedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        let typedToken = token
        Task {
            isAdding = true
            status = nil
            defer { isAdding = false }
            let failure = await workbench.addServer(url: typedURL, token: typedToken)
            token = ""   // clear the token field after every attempt, success or failure
            if let failure {
                status = StatusLine(text: Plain.loginFailure(exitCode: failure.exitCode, reason: failure.diagnostic?.reason, url: typedURL), tone: .orange)
            } else {
                let normalized = AppConfig.normalizeServerURL(typedURL) ?? typedURL
                status = StatusLine(text: "Logged in. Boards from \(normalized) are in the sidebar.", tone: .accent)
            }
        }
    }

    // MARK: - added

    @ViewBuilder private var addedSection: some View {
        if !workbench.config.folders.isEmpty || !workbench.config.servers.isEmpty || !workbench.hidden.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("ADDED")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Palette.muted)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(workbench.config.folders, id: \.path) { folder in
                        addedRow(folder.path, label: "Remove") {
                            Task { await workbench.removeFolder(folder.path) }
                        }
                    }
                    ForEach(workbench.config.servers, id: \.id) { server in
                        addedRow(server.url, label: "Remove") {
                            Task { await workbench.removeServer(id: server.id) }
                        }
                    }
                    ForEach(workbench.hidden, id: \.id) { entry in
                        addedRow(entry.name, label: "Show") {
                            workbench.unhide(boardID: entry.id)
                        }
                    }
                }
            }
        }
    }

    private func addedRow(_ text: String, label: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Text(text)
                .font(.caption.monospaced())
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button(label, action: action)
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .help(label)
        }
    }
}
