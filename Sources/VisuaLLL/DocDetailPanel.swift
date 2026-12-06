import SwiftUI
import LLLCore
import LLLClient

/// The right-edge panel for one doc hit: the doc's body, fetched on demand.
/// Read-only; the panel fetches.
struct DocDetailPanel: View {
    let entry: Workbench.Entry
    let slug: String
    let title: String
    let onClose: () -> Void

    @State private var docBody: String?
    @State private var failure: CommandFailure?
    @State private var loading = true

    var body: some View {
        VStack(spacing: 0) {
            closeRow
            ScrollView(.vertical, showsIndicators: false) {
                content
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
            }
        }
        .background(Palette.panel)
        .frame(maxHeight: .infinity)
        .task(id: slug) { await fetch() }
    }

    // MARK: - close button

    private var closeRow: some View {
        HStack {
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.muted)
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.06), in: Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help("Close (Esc)")
        }
        .padding(.top, 12)
        .padding(.trailing, 14)
        .padding(.leading, 14)
    }

    // MARK: - content

    @ViewBuilder
    private var content: some View {
        if loading {
            VStack {
                Spacer()
                Text("Loading…")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
                Spacer()
            }
            .frame(maxWidth: .infinity, minHeight: 420)
        } else if let failure {
            VStack {
                Spacer()
                Text("Could not load: \(failureReason(failure))")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .frame(maxWidth: .infinity, minHeight: 420)
            .padding(.horizontal, 8)
        } else if let docBody {
            VStack(alignment: .leading, spacing: 12) {
                Text(slug.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Palette.muted)
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                markdown(docBody)
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                    .textSelection(.enabled)
            }
            .padding(.top, 8)
        } else {
            VStack {
                Spacer()
                Text("Empty doc.")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
                Spacer()
            }
            .frame(maxWidth: .infinity, minHeight: 420)
        }
    }

    private func failureReason(_ failure: CommandFailure) -> String {
        if let diagnostic = failure.diagnostic, !diagnostic.reason.isEmpty {
            return diagnostic.reason
        }
        return "exit code \(failure.exitCode)"
    }

    private func fetch() async {
        loading = true
        failure = nil
        switch await entry.session.client.docBody(slug: slug) {
        case .success(let body):
            self.docBody = body
        case .failure(let failure):
            self.failure = failure
        }
        loading = false
    }
}
