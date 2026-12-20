import AppKit
import SwiftUI
import XCTest

@MainActor
final class ContentViewUITests: PanelUITestCase {
    func testDoubleClickRowRenamesItem() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Buy milk")

        let host = hostView(for: store)
        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        XCTAssertEqual(textField.stringValue, "Buy milk")

        edit(textField, to: "Buy oat milk")
        submit(textField)

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Buy oat milk"] })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host) == nil })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Buy oat milk"])
    }

    func testDoubleClickAnotherRowSavesCurrentRename() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "First")
        store.add(title: "Second")

        let host = hostView(for: store)
        let firstRow = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(firstRow, at: NSPoint(x: firstRow.bounds.midX, y: firstRow.bounds.midY))

        let firstField = try XCTUnwrap(waitForTextField(in: host))
        edit(firstField, to: "First updated")

        let secondRow = try XCTUnwrap(waitForRowView(at: 1, in: host))
        doubleClick(secondRow, at: NSPoint(x: secondRow.bounds.midX, y: secondRow.bounds.midY))

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["First updated", "Second"] })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host)?.stringValue == "Second" })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["First updated", "Second"])
    }

    func testClearingNameWhileRenamingRemovesItem() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Temp")

        let host = hostView(for: store)
        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "   ")
        submit(textField)

        XCTAssertTrue(waitUntil { store.items.isEmpty })
        XCTAssertTrue(Store(fileURL: fileURL).items.isEmpty)
    }

    func testCheckingRowSavesRenameInProgress() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Buy milk")

        let host = hostView(for: store)
        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "Buy oat milk")

        let fieldFrame = textField.convert(textField.bounds, to: rowView)
        click(rowView, at: NSPoint(x: fieldFrame.minX - 19, y: fieldFrame.midY))

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Buy oat milk"] && store.items.first?.isDone == true })
        let reloaded = Store(fileURL: fileURL)
        XCTAssertEqual(reloaded.items.map(\.title), ["Buy oat milk"])
        XCTAssertEqual(reloaded.items.first?.isDone, true)
    }

    func testCheckingAnotherRowSavesRenameInProgress() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "First")
        store.add(title: "Second")

        let host = hostView(for: store)
        let firstRow = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(firstRow, at: NSPoint(x: firstRow.bounds.midX, y: firstRow.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "First updated")

        let secondRow = try XCTUnwrap(waitForRowView(at: 1, in: host))
        let fieldFrame = textField.convert(textField.bounds, to: firstRow)
        let checkboxPoint = firstRow.convert(NSPoint(x: fieldFrame.minX - 19, y: fieldFrame.midY), to: secondRow)
        click(secondRow, at: NSPoint(x: checkboxPoint.x, y: secondRow.bounds.midY))

        XCTAssertTrue(waitUntil {
            store.items.map(\.title) == ["First updated", "Second"]
                && store.items.map(\.isDone) == [false, true]
        })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host) == nil })
        let reloaded = Store(fileURL: fileURL)
        XCTAssertEqual(reloaded.items.map(\.title), ["First updated", "Second"])
        XCTAssertEqual(reloaded.items.map(\.isDone), [false, true])
    }

    func testCheckingAnotherRowRemovesClearedRename() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "First")
        store.add(title: "Second")

        let host = hostView(for: store)
        let firstRow = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(firstRow, at: NSPoint(x: firstRow.bounds.midX, y: firstRow.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "   ")

        let secondRow = try XCTUnwrap(waitForRowView(at: 1, in: host))
        let fieldFrame = textField.convert(textField.bounds, to: firstRow)
        let checkboxPoint = firstRow.convert(NSPoint(x: fieldFrame.minX - 19, y: fieldFrame.midY), to: secondRow)
        click(secondRow, at: NSPoint(x: checkboxPoint.x, y: secondRow.bounds.midY))

        XCTAssertTrue(waitUntil {
            store.items.map(\.title) == ["Second"]
                && store.items.map(\.isDone) == [true]
        })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host) == nil })
        let reloaded = Store(fileURL: fileURL)
        XCTAssertEqual(reloaded.items.map(\.title), ["Second"])
        XCTAssertEqual(reloaded.items.map(\.isDone), [true])
    }

    func testOpeningHistorySavesRenameInProgress() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Buy milk")

        let host = hostView(for: store)
        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "Buy oat milk")

        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        click(host, at: NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY))

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Buy oat milk"] })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host) == nil })
        XCTAssertTrue(waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == 0 })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Buy oat milk"])
    }

    func testQuittingSavesRenameInProgress() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Buy milk")

        let host = hostView(for: store)
        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "Buy oat milk")

        NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: NSApp)

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Buy oat milk"] })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Buy oat milk"])
    }
}
