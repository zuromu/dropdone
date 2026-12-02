import AppKit
import SwiftUI
import XCTest

@MainActor
final class PanelFlowsUITests: PanelUITestCase {
    func testAddButtonCreatesEditableItemAndSavesOnSubmit() throws {
        let store = Store(fileURL: fileURL)
        let host = hostView(for: store)

        clickAddButton(in: host)

        let textField = try XCTUnwrap(waitForTextField(in: host))
        XCTAssertEqual(textField.stringValue, "")

        edit(textField, to: "Buy bread")
        submit(textField)

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Buy bread"] })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host) == nil })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Buy bread"])
    }

    func testAddButtonWithEmptyNameRemovesPlaceholderOnSubmit() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Keep me")
        let host = hostView(for: store)

        clickAddButton(in: host)

        let textField = try XCTUnwrap(waitForTextField(in: host))
        submit(textField)

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Keep me"] })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host) == nil })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Keep me"])
    }

    func testAddButtonSavesActiveRenameAndEditsNewRow() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "First")
        let host = hostView(for: store)

        let firstRow = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(firstRow, at: NSPoint(x: firstRow.bounds.midX, y: firstRow.bounds.midY))

        let firstField = try XCTUnwrap(waitForTextField(in: host))
        edit(firstField, to: "First updated")

        clickAddButton(in: host)

        XCTAssertTrue(waitUntil { store.items.first?.title == "First updated" })
        let newField = try XCTUnwrap(waitForTextField(in: host) { $0.stringValue.isEmpty })

        edit(newField, to: "Second")
        submit(newField)

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["First updated", "Second"] })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["First updated", "Second"])
    }

    func testCheckingAndUncheckingRowTogglesDoneState() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 60)
        store.add(title: "Walk dog")
        let host = hostView(for: store)

        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        clickCheckbox(in: rowView)

        XCTAssertTrue(waitUntil { store.items.first?.isDone == true })
        XCTAssertEqual(Store(fileURL: fileURL).items.first?.isDone, true)

        let checkedRow = try XCTUnwrap(waitForRowView(at: 0, in: host))
        clickCheckbox(in: checkedRow)

        XCTAssertTrue(waitUntil { store.items.first?.isDone == false })
        XCTAssertEqual(Store(fileURL: fileURL).items.first?.isDone, false)
    }

    func testClosingPanelSavesRenameInProgress() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Draft task")
        let host = hostView(for: store)

        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "Saved on close")

        window?.contentView = nil
        pumpRunLoop()

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Saved on close"] })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Saved on close"])
    }

    func testHistoryRestoresItemBackToOpenList() throws {
        let now = Date()
        try writeSavedItems([
            Item(title: "Open item"),
            Item(title: "Finished item", isDone: true, completedAt: now.addingTimeInterval(-120)),
        ])
        let store = Store(fileURL: fileURL)
        let host = hostView(for: store)

        clickHistoryToggle(in: host)
        let historyRow = try XCTUnwrap(waitForRowView(at: 0, in: host))

        clickRestoreButton(in: historyRow)

        XCTAssertTrue(waitUntil { store.history.isEmpty })
        XCTAssertEqual(store.openItems.map(\.title), ["Open item", "Finished item"])
        XCTAssertEqual(Store(fileURL: fileURL).openItems.map(\.title), ["Open item", "Finished item"])

        clickHistoryToggle(in: host)
        XCTAssertTrue(waitForTableRowCount(2, in: host))
    }

    func testClearHistoryRequiresConfirmationAndRemovesJustCheckedItems() throws {
        let now = Date()
        try writeSavedItems([
            Item(title: "Still open"),
            Item(title: "Already finished", isDone: true, completedAt: now.addingTimeInterval(-120)),
        ])
        let store = Store(fileURL: fileURL, archiveDelay: 60)
        let justDone = store.add(title: "Just checked")
        store.toggle(justDone)

        let host = hostView(for: store)
        clickHistoryToggle(in: host)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        // First click arms confirmation without deleting.
        clickClearButton(in: host)
        XCTAssertEqual(store.history.map(\.title), ["Already finished"])
        XCTAssertEqual(store.items.count, 3)

        // Second click clears finished and recently checked items, keeping open ones.
        clickClearButton(in: host)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
        XCTAssertEqual(store.items.map(\.title), ["Still open"])
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Still open"])
        XCTAssertTrue(waitForTableRowCount(0, in: host))
    }

    func testClearConfirmationResetsWhenGoingBackOrRestoringItem() throws {
        let now = Date()
        try writeSavedItems([
            Item(title: "First finished", isDone: true, completedAt: now.addingTimeInterval(-120)),
            Item(title: "Second finished", isDone: true, completedAt: now.addingTimeInterval(-60)),
        ])
        let store = Store(fileURL: fileURL)
        let host = hostView(for: store)

        clickHistoryToggle(in: host)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        // Arm Clear, then switch Back and return to History.
        clickClearButton(in: host)
        XCTAssertEqual(store.history.count, 2)

        clickHistoryToggle(in: host)
        XCTAssertTrue(waitForTableRowCount(0, in: host))
        clickHistoryToggle(in: host)
        let historyRow = try XCTUnwrap(waitForRowView(at: 0, in: host))

        // Because Back reset confirmation, one click only re-arms Clear without deleting.
        clickClearButton(in: host)
        XCTAssertEqual(store.history.count, 2)

        // Restoring one item changes store.history, which must reset confirmation again.
        clickRestoreButton(in: historyRow)
        XCTAssertTrue(waitUntil { store.history.count == 1 })
        XCTAssertTrue(waitForTableRowCount(1, in: host))

        // One click after restoring only arms Clear, keeping the remaining history item.
        clickClearButton(in: host)
        XCTAssertEqual(store.history.count, 1)

        // A second click now confirms and deletes the remaining history item.
        clickClearButton(in: host)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
        XCTAssertTrue(Store(fileURL: fileURL).history.isEmpty)
    }

    func testClearButtonIsDisabledWhenHistoryIsEmpty() {
        let store = Store(fileURL: fileURL, archiveDelay: 60)
        store.add(title: "Open only")
        let justChecked = store.add(title: "Just checked")
        store.toggle(justChecked)
        let host = hostView(for: store)

        clickHistoryToggle(in: host)
        XCTAssertTrue(waitForTableRowCount(0, in: host))

        // Clicking Clear twice must do nothing while History is empty, even with a recently checked item.
        clickClearButton(in: host)
        clickClearButton(in: host)

        XCTAssertEqual(store.items.map(\.title), ["Open only", "Just checked"])
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Open only", "Just checked"])
    }
}
