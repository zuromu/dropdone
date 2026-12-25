import AppKit
import SwiftUI
import XCTest

final class LongListAddUITests: PanelUITestCase {
    func testAddOnLongListScrollsToNewEditableRowAndSavesTitle() throws {
        let store = makeLongStore()
        let host = hostView(for: store, height: 408)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        try click(host, at: addButtonPoint(in: host))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        XCTAssertEqual(textField.stringValue, "")
        let tableView = try XCTUnwrap(firstSubview(of: NSTableView.self, in: host))
        XCTAssertTrue(
            waitUntil {
                tableView.visibleRect.contains(tableView.rect(ofRow: 20)) && !textField.visibleRect.isEmpty
            }
        )

        edit(textField, to: "Item 21")
        submit(textField)

        XCTAssertTrue(waitUntil { store.items.count == 21 && store.items.last?.title == "Item 21" })
        XCTAssertEqual(Store(fileURL: fileURL).items.last?.title, "Item 21")
    }

    func testAddOnLongListWithWrappedTitlesScrollsToNewRow() throws {
        let store = Store(fileURL: fileURL)
        for index in 1 ... 20 {
            store.add(title: "Long checklist item number \(index) that wraps across more than one line")
        }

        let host = hostView(for: store, height: 408)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        try click(host, at: addButtonPoint(in: host))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        XCTAssertEqual(textField.stringValue, "")
        let tableView = try XCTUnwrap(firstSubview(of: NSTableView.self, in: host))
        XCTAssertTrue(
            waitUntil {
                tableView.visibleRect.contains(tableView.rect(ofRow: 20)) && !textField.visibleRect.isEmpty
            }
        )
    }

    func testAddOnLongListThenHistoryDoesNotLeaveBlankItem() throws {
        let store = makeLongStore()
        let host = hostView(for: store, height: 408)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        let addPoint = try addButtonPoint(in: host)
        let historyPoint = try historyButtonPoint(in: host)
        click(host, at: addPoint, pump: false)
        click(host, at: historyPoint)

        XCTAssertTrue(waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == 0 })
        XCTAssertEqual(store.items.count, 20)
        XCTAssertFalse(store.items.contains { $0.title.isEmpty })
    }

    func testAddTwiceQuicklyOnLongListDoesNotLeaveBlankItem() throws {
        let store = makeLongStore()
        let host = hostView(for: store, height: 408)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        let addPoint = try addButtonPoint(in: host)
        click(host, at: addPoint, pump: false)
        click(host, at: addPoint)

        let textField = try XCTUnwrap(waitForTextField(in: host))
        XCTAssertEqual(textField.stringValue, "")
        XCTAssertEqual(store.items.count, 21)
    }

    func testAddOnLongListThenDoubleClickFirstRowRemovesBlankItem() throws {
        let store = makeLongStore()
        let host = hostView(for: store, height: 408)
        let firstRow = try XCTUnwrap(waitForRowView(at: 0, in: host))

        try click(host, at: addButtonPoint(in: host), pump: false)
        click(firstRow, at: NSPoint(x: firstRow.bounds.midX, y: firstRow.bounds.midY), count: 2)

        let textField = try XCTUnwrap(waitForTextField(in: host))
        XCTAssertEqual(textField.stringValue, "Item 1")
        XCTAssertEqual(store.items.count, 20)
        XCTAssertFalse(store.items.contains { $0.title.isEmpty })
    }

    func testAddOnLongListThenClosingPanelRemovesBlankItem() throws {
        let store = makeLongStore()
        let host = hostView(for: store, height: 408)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        try click(host, at: addButtonPoint(in: host), pump: false)

        window?.contentView = nil
        window?.close()
        pumpRunLoop()

        XCTAssertTrue(waitUntil { store.items.count == 20 })
        XCTAssertFalse(store.items.contains { $0.title.isEmpty })
    }

    func testAddOnLongListSavesRenameInProgressOnFirstRow() throws {
        let store = makeLongStore()
        let host = hostView(for: store, height: 408)
        let firstRow = try XCTUnwrap(waitForRowView(at: 0, in: host))
        click(firstRow, at: NSPoint(x: firstRow.bounds.midX, y: firstRow.bounds.midY), count: 2)

        let firstField = try XCTUnwrap(waitForTextField(in: host))
        edit(firstField, to: "Item 1 updated")

        try click(host, at: addButtonPoint(in: host))

        XCTAssertTrue(waitUntil { store.items.first?.title == "Item 1 updated" })
        let newField = try XCTUnwrap(waitForTextField(in: host, matching: { $0.stringValue == "" }))
        edit(newField, to: "Item 21")
        submit(newField)

        XCTAssertTrue(waitUntil { store.items.count == 21 && store.items.last?.title == "Item 21" })
        let reloaded = Store(fileURL: fileURL)
        XCTAssertEqual(reloaded.items.first?.title, "Item 1 updated")
        XCTAssertEqual(reloaded.items.last?.title, "Item 21")
    }

    func testAddThenTypeAndOpenHistorySavesNewItem() throws {
        let store = makeLongStore()
        let host = hostView(for: store, height: 408)
        _ = try XCTUnwrap(waitForRowView(at: 0, in: host))

        try click(host, at: addButtonPoint(in: host))

        let newField = try XCTUnwrap(waitForTextField(in: host))
        edit(newField, to: "Item 21 draft")

        try click(host, at: historyButtonPoint(in: host))

        XCTAssertTrue(waitUntil { store.items.count == 21 && store.items.last?.title == "Item 21 draft" })
        XCTAssertEqual(Store(fileURL: fileURL).items.last?.title, "Item 21 draft")
    }
}

private extension LongListAddUITests {
    func makeLongStore(count: Int = 20) -> Store {
        let store = Store(fileURL: fileURL)
        for index in 1 ... count {
            store.add(title: "Item \(index)")
        }
        return store
    }

    func addButtonPoint(in host: NSView) throws -> NSPoint {
        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        return NSPoint(x: 34, y: menuFrame.midY)
    }

    func historyButtonPoint(in host: NSView) throws -> NSPoint {
        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        return NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY)
    }
}
