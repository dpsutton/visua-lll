import SwiftUI
import LLLCore
import LLLClient

/// The activity view: the live event feed in plain sentences, newest first.
struct ActivityView: View {
    let entry: Workbench.Entry
    var onSelect: (String) -> Void = { _ in }

    private var events: [WatchEvent] { entry.session.state.activity }

    var body: some View {
        if events.isEmpty {
            VStack {
                Spacer()
                Text("No activity since the app started. Changes appear here as they happen.")
                    .font(.callout)
                    .foregroundStyle(Palette.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 480)
                Spacer()
            }
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(events, id: \.cursor) { event in
                        ActivityRow(event: event, onSelect: onSelect)
                    }
                }
            }
        }
    }
}

/// One activity row: time, key, description, author (muted, with agent label).
struct ActivityRow: View {
    let event: WatchEvent
    var onSelect: (String) -> Void = { _ in }

    private var timeText: String {
        guard let date = event.created else { return "" }
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        return String(format: "%02d:%02d:%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    private var authorText: String {
        let name = event.authorName.isEmpty ? event.author : event.authorName
        return event.agent.isEmpty ? name : "\(name) (\(event.agent))"
    }

    var body: some View {
        Button(action: { onSelect(event.key) }) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(timeText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.muted)
                    .frame(width: 62, alignment: .leading)
                    .lineLimit(1)
                Text(event.key)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.text)
                    .frame(width: 64, alignment: .leading)
                    .lineLimit(1)
                Text(describe(event))
                    .font(.callout)
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
                    .truncationMode(.tail)
                Spacer(minLength: 12)
                Text(authorText)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .overlay(alignment: .bottom) {
                Palette.line
                    .frame(height: 1)
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.plain)
        .disabled(event.key.isEmpty)
    }
}
