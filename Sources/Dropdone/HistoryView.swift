import SwiftUI

/// The finished items, newest first. Restore puts one back on the list.
struct HistoryView: View {
    let store: Store

    /// The day and time, or the day and year for an item from another year.
    static func format(for date: Date, now: Date = .now) -> Date.FormatStyle {
        let day = Date.FormatStyle.dateTime.day().month()
        return Calendar.current.isDate(date, equalTo: now, toGranularity: .year) ? day.hour().minute() : day.year()
    }

    var body: some View {
        List {
            ForEach(store.history) { item in
                HStack(spacing: 10) {
                    Button {
                        // The next item moves up under the pointer, so a double click must not put it back too.
                        if let event = NSApp.currentEvent, event.type == .leftMouseUp, event.clickCount > 1 { return }
                        store.toggle(item.id)
                    } label: {
                        Image(systemName: "arrow.uturn.backward.circle")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Put back on the list")
                    .accessibilityLabel("Put back on the list")

                    Text(item.title)
                        .strikethrough()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let date = item.completedAt {
                        Text(date, format: Self.format(for: date))
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                .contextMenu {
                    Button("Delete", role: .destructive) {
                        store.delete(item.id)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .animation(.smooth, value: store.history)
        .overlay {
            if store.history.isEmpty {
                Text("No history yet")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
