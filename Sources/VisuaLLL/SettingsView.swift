import SwiftUI
import AppKit
import LLLCore
import LLLClient

/// The Settings window: the five built-in rules, each with three switches
/// (notify / sound / bounce) and the stuck threshold in hours.
/// DESIGN.md style: canvas background, panel cards, muted secondary text.
struct SettingsView: View {
    let workbench: Workbench

    struct Display {
        let title: String
        let subtitle: String
    }

    private let display: [RuleKind: Display] = [
        .waitingForMe: Display(title: "Waiting for me",
                              subtitle: "When an issue starts waiting for you"),
        .waitingOnDirector: Display(title: "Waiting on director",
                                    subtitle: "When an issue needs its director assigned"),
        .botClaimEnded: Display(title: "My bots released",
                                subtitle: "When one of your bots finishes or loses a claim"),
        .stuck: Display(title: "Stuck issues",
                        subtitle: "When an open issue has not moved for a while"),
        .connection: Display(title: "Board connection",
                             subtitle: "When a board goes offline or comes back"),
    ]

    private var rules: RuleSettings { workbench.config.rules }

    private func setting(_ kind: RuleKind) -> RuleSetting { rules.rules[kind] ?? RuleSetting() }

    private func setRule(_ kind: RuleKind, _ mutate: (inout RuleSetting) -> Void) {
        var next = rules
        var s = next.rules[kind] ?? RuleSetting()
        mutate(&s)
        next.rules[kind] = s
        workbench.setRules(next)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                ForEach(RuleKind.allCases, id: \.self) { kind in
                    ruleCard(kind)
                }
                stuckCard
                hooksCard
                Text("Notifications appear on the Dock and in Notification Center; sound plays, Dock attention requests a bounce. The app only runs lll — nothing here talks to the server.")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                Spacer(minLength: 24)
            }
            .padding(24)
        }
        .frame(width: 560, height: 600)
        .background(Palette.canvas)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rules")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.text)
            Text("Each rule can play a sound, bounce the Dock, and send a notification.")
                .font(.callout)
                .foregroundStyle(Palette.muted)
        }
    }

    private func ruleCard(_ kind: RuleKind) -> some View {
        let s = setting(kind)
        return VStack(alignment: .leading, spacing: 12) {
            Text(display[kind]?.title ?? "")
                .font(.headline)
                .foregroundStyle(Palette.text)
            Text(display[kind]?.subtitle ?? "")
                .font(.caption)
                .foregroundStyle(Palette.muted)
            HStack(spacing: 20) {
                Toggle("Notify", isOn: binding(kind, \.notify))
                    .toggleStyle(.switch)
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                    .onChange(of: s.notify) { _, on in
                        if on { RuleActions.requestAuthorizationIfNeeded() }
                    }
                Toggle("Sound", isOn: binding(kind, \.sound))
                    .toggleStyle(.switch)
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                Toggle("Bounce", isOn: binding(kind, \.bounce))
                    .toggleStyle(.switch)
                    .font(.callout)
                    .foregroundStyle(Palette.text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.line, lineWidth: 1)
        }
    }

    private func binding(_ kind: RuleKind, _ keyPath: WritableKeyPath<RuleSetting, Bool>) -> Binding<Bool> {
        Binding(get: { setting(kind)[keyPath: keyPath] },
                set: { newValue in
                    setRule(kind) { $0[keyPath: keyPath] = newValue }
                })
    }

    private var stuckCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Stuck threshold")
                .font(.headline)
                .foregroundStyle(Palette.text)
            Text("When an open issue has not moved for this long")
                .font(.caption)
                .foregroundStyle(Palette.muted)
            HStack {
                Stepper(value: stuckBinding, in: 1...168, step: 1) {
                    Text("\(rules.stuckAfterHours) h")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(Palette.text)
                }
                .labelsHidden()
                Text("hours")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.line, lineWidth: 1)
        }
    }

    private func hookOutcome(_ hook: HookStatus) -> String {
        switch hook.lastOutcome {
        case nil: return "never ran"
        case .ok: return "ok"
        case let .failed(exitCode, stderr):
            return stderr.isEmpty ? "exit \(exitCode)" : "exit \(exitCode): \(stderr)"
        case .timedOut: return "timed out"
        case .couldNotStart: return "could not start"
        }
    }

    private var hooksCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hooks")
                .font(.headline)
                .foregroundStyle(Palette.text)
            Text("Executables in this folder run on board events")
                .font(.caption)
                .foregroundStyle(Palette.muted)
            Text(workbench.store.hooksDirectory.path)
                .font(.caption.monospaced())
                .foregroundStyle(Palette.text)
                .textSelection(.enabled)
                .lineLimit(2)
                .truncationMode(.middle)
            if workbench.hooks.hooks.isEmpty {
                Text("Off: put an executable in this folder to turn hooks on")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
            } else {
                ForEach(workbench.hooks.hooks) { hook in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(hook.name)
                            .font(.callout.monospaced())
                            .foregroundStyle(Palette.text)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 8)
                        Text("\(hook.runs) runs, \(hook.failures) failed")
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                            .monospacedDigit()
                            .fixedSize()
                        Text(hookOutcome(hook))
                            .font(.caption.monospaced())
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            Button("Rescan") { workbench.hooks.rescan() }
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(Palette.line, lineWidth: 1)
        }
        .onAppear { workbench.hooks.rescan() }
    }

    private var stuckBinding: Binding<Int> {
        Binding(get: { rules.stuckAfterHours },
                set: { newValue in
                    var next = rules
                    next.stuckAfterHours = newValue
                    workbench.setRules(next)
                })
    }
}
