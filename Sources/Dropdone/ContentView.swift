import SwiftUI

struct ContentView: View {
    let store: Store
    @State private var editingID: Item.ID?
    /// Rows whose text field is mounted, so we know whether a row can save or remove itself.
    @State private var activeEditorIDs: Set<Item.ID> = []
    @State private var pendingNewItemID: Item.ID?
    @State private var scrollTask: Task<Void, Never>?
    @State private var showHistory = false
    @State private var opensAtLogin = LoginItem.isEnabled
    /// Clear asks for a second click, because it deletes for good.
    @State private var confirmClear = false

    private let rowHeight: CGFloat = 40
    private let minRows: CGFloat = 3
    private let topPadding: CGFloat = 8
    private let footerHeight: CGFloat = 48
    private let maxListHeight: CGFloat = 360

    /// The panel grows with the list, but stops growing at maxListHeight.
    private var listHeight: CGFloat {
        let count = showHistory ? store.history.count : store.openItems.count
        // Never smaller than minRows, so the window does not jump on every change.
        let rows = max(CGFloat(count), minRows)
        return min(rows * rowHeight + topPadding, maxListHeight)
    }

    /// Writes through to LoginItem without an onChange feedback loop if the system rejects or defers it.
    private var openAtLoginBinding: Binding<Bool> {
        Binding(
            get: { opensAtLogin },
            set: { wanted in
                LoginItem.set(wanted)
                // If the system said no or needs approval, show the real state again.
                opensAtLogin = LoginItem.isEnabled
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if showHistory {
                HistoryView(store: store)
                    .padding(.top, topPadding)
                    .frame(height: listHeight)
                    .transition(.opacity)
            } else {
                ScrollViewReader { proxy in
                    List {
                        ForEach(store.openItems) { item in
                            ItemRow(
                                item: item,
                                store: store,
                                editingID: $editingID,
                                activeEditorIDs: $activeEditorIDs
                            )
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
                        }
                        .onMove { source, destination in
                            store.move(from: source, to: destination)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .contentMargins(.horizontal, 12, for: .scrollContent)
                    .padding(.top, topPadding)
                    .frame(height: listHeight)
                    .animation(.smooth, value: store.openItems)
                    .onChange(of: editingID) { _, id in
                        discardUnmountedBlankItems()
                        guard editingID == id else { return }
                        scrollTask?.cancel()
                        scrollTask = nil
                        guard let id else {
                            pendingNewItemID = nil
                            return
                        }
                        let isNewItem = pendingNewItemID == id
                        pendingNewItemID = nil
                        proxy.scrollTo(id, anchor: isNewItem ? .bottom : nil)
                        guard isNewItem else { return }
                        // Offscreen rows use estimated heights and NSTableView can mount a row in its
                        // overdraw buffer before it enters the visible area, so settle after it mounts.
                        scrollTask = Task { @MainActor in
                            var settlePasses = 0
                            for _ in 0 ..< 100 {
                                try? await Task.sleep(for: .milliseconds(30))
                                guard !Task.isCancelled, editingID == id else { return }
                                proxy.scrollTo(id, anchor: .bottom)
                                if activeEditorIDs.contains(id) {
                                    settlePasses += 1
                                    if settlePasses >= 2 {
                                        break
                                    }
                                }
                            }
                            if !Task.isCancelled {
                                scrollTask = nil
                            }
                        }
                    }
                    .onDisappear {
                        scrollTask?.cancel()
                        scrollTask = nil
                    }
                    .overlay {
                        if store.openItems.isEmpty {
                            Text("Nothing to do")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .transition(.opacity)
            }

            if store.saveFailed {
                Text("Your last changes are not saved. Is the disk full?")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding([.horizontal, .top], 12)
            }

            HStack(spacing: 16) {
                if showHistory {
                    Button(confirmClear ? "Clear all?" : "Clear") {
                        if confirmClear {
                            // A double click must not answer its own question.
                            let event = NSApp.currentEvent
                            if let event, event.type == .leftMouseUp, event.clickCount > 1 { return }
                            store.clearHistory()
                            confirmClear = false
                        } else {
                            confirmClear = true
                        }
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(confirmClear ? Color.red : Color.primary)
                    .disabled(store.history.isEmpty)
                } else {
                    Button {
                        let id = store.add()
                        pendingNewItemID = id
                        editingID = id
                        discardUnmountedBlankItems()
                    } label: {
                        Label("Add", systemImage: "plus")
                            // Without this, a click between the plus and the word does nothing.
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("n")
                    .help("Add an item (Command-N)")
                }

                Spacer()

                Button(showHistory ? "Back" : "History") {
                    editingID = nil
                    pendingNewItemID = nil
                    discardUnmountedBlankItems()
                    confirmClear = false
                    showHistory.toggle()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Menu {
                    Toggle("Open at login", isOn: openAtLoginBinding)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .foregroundStyle(.secondary)
                .accessibilityLabel("More options")

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .keyboardShortcut("q")
            }
            .padding(12)
            .frame(height: footerHeight)
        }
        .animation(.smooth, value: showHistory)
        .frame(width: 320)
        .background(.clear)
        .onAppear {
            opensAtLogin = LoginItem.isEnabled
        }
        .onDisappear {
            scrollTask?.cancel()
            scrollTask = nil
            pendingNewItemID = nil
            if let id = editingID, !activeEditorIDs.contains(id) {
                editingID = nil
            }
            discardUnmountedBlankItems()
        }
        // The popover keeps this view when it closes, so onDisappear cannot be relied on here.
        .onReceive(NotificationCenter.default.publisher(for: NSPopover.willCloseNotification)) { _ in
            confirmClear = false
        }
        .onChange(of: store.history) {
            confirmClear = false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            opensAtLogin = LoginItem.isEnabled
        }
    }

    /// Removes empty items that were abandoned before their text field ever appeared.
    private func discardUnmountedBlankItems() {
        let abandoned = store.items
            .filter { $0.title.isEmpty && $0.id != editingID && !activeEditorIDs.contains($0.id) }
            .map(\.id)
        for id in abandoned {
            store.delete(id)
        }
    }
}
