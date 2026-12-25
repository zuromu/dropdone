import SwiftUI

struct ItemRow: View {
    let item: Item
    let store: Store
    @Binding var editingID: Item.ID?
    @Binding var activeEditorIDs: Set<Item.ID>

    @State private var draft = ""
    @State private var isEditingDraft = false
    @FocusState private var isFocused: Bool

    private var isEditing: Bool {
        editingID == item.id
    }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                // Save any active rename first. An empty name removes the item, so the toggle does nothing.
                finishEditing()
                if editingID != nil {
                    editingID = nil
                }
                store.toggle(item.id)
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isDone ? Color.accentColor : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isDone ? "Mark as not done" : "Mark as done")

            if isEditing {
                TextField("What needs doing?", text: $draft)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .onSubmit(finishEditing)
                    .onExitCommand(perform: finishEditing)
                    .onAppear {
                        // Closing the panel can show the field once more after saving, still with the old name.
                        guard isEditing else { return }
                        draft = item.title
                        isEditingDraft = true
                        activeEditorIDs.insert(item.id)
                        isFocused = true
                    }
                    .onDisappear(perform: finishEditing)
                    .onReceive(
                        NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
                    ) { _ in
                        finishEditing()
                    }
                    // macOS 26 can close the panel without calling onDisappear, which would lose a new item.
                    .onReceive(NotificationCenter.default.publisher(for: NSPopover.willCloseNotification)) { _ in
                        finishEditing()
                    }
                    .onChange(of: isFocused) { _, focused in
                        if !focused {
                            finishEditing()
                        }
                    }
            } else {
                Text(item.title)
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        editingID = item.id
                    }
                    // A double click is hard to find with VoiceOver, so its Actions menu offers the rename too.
                    // A checked row leaves the list soon, which would cut a rename off halfway.
                    .accessibilityActions {
                        if !item.isDone {
                            Button("Rename") {
                                editingID = item.id
                            }
                        }
                    }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .rect(cornerRadius: 14))
        // A checked row fades while the undo time runs, then leaves the list.
        .opacity(item.isDone ? 0.55 : 1)
        .animation(.smooth, value: item.isDone)
        .contextMenu {
            Button("Delete", role: .destructive) {
                store.delete(item.id)
            }
        }
    }

    private func finishEditing() {
        // Return, Escape, losing focus, switching away, toggling, or quitting all end up here, so only run once.
        guard isEditingDraft else { return }
        isEditingDraft = false
        activeEditorIDs.remove(item.id)
        if editingID == item.id {
            editingID = nil
        }
        store.rename(item.id, to: draft)
    }
}
