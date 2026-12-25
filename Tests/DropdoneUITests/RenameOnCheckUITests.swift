import AppKit
import XCTest

/// Checking off one row while another row is being renamed.
final class RenameOnCheckUITests: PanelUITestCase {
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
}
