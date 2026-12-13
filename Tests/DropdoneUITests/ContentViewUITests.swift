import AppKit
import SwiftUI
import XCTest

@MainActor
final class ContentViewUITests: XCTestCase {
    private var fileURL: URL!
    private var window: NSWindow?

    override func setUp() {
        super.setUp()
        NSApplication.shared.setActivationPolicy(.prohibited)
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
    }

    override func tearDown() {
        window?.contentView = nil
        window?.close()
        window = nil
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        super.tearDown()
    }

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

// MARK: - Hosting and interaction helpers

private extension ContentViewUITests {
    func hostView(for store: Store) -> NSHostingView<ContentView> {
        let hostingView = NSHostingView(rootView: ContentView(store: store))
        hostingView.frame = NSRect(x: 0, y: 0, width: 320, height: 320)

        let testWindow = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 320, height: 320),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        testWindow.alphaValue = 0
        testWindow.isReleasedWhenClosed = false
        testWindow.contentView = hostingView
        testWindow.orderBack(nil)
        testWindow.layoutIfNeeded()
        testWindow.displayIfNeeded()
        window = testWindow
        pumpRunLoop()
        return hostingView
    }

    func pumpRunLoop(for duration: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date().addingTimeInterval(duration))
    }

    func waitUntil(timeout: TimeInterval = 5, condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return true
            }
            pumpRunLoop(for: 0.02)
        }
        return condition()
    }

    func waitForRowView(at row: Int, in root: NSView) -> NSTableRowView? {
        var found: NSTableRowView?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            root.window?.displayIfNeeded()
            guard let tableView = firstSubview(of: NSTableView.self, in: root),
                  row < tableView.numberOfRows,
                  let rowView = tableView.rowView(atRow: row, makeIfNecessary: false),
                  !rowView.subviews.isEmpty,
                  rowView.bounds.width > 0,
                  rowView.bounds.height > 0
            else { return false }
            found = rowView
            return true
        }
        return found
    }

    func waitForTextField(in root: NSView) -> NSTextField? {
        var found: NSTextField?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            found = editableTextField(in: root)
            return found != nil
        }
        return found
    }

    func editableTextField(in root: NSView) -> NSTextField? {
        firstSubview(of: NSTextField.self, in: root) { $0.isEditable }
    }

    func firstSubview<T: NSView>(
        of type: T.Type,
        in view: NSView,
        where predicate: (T) -> Bool = { _ in true }
    ) -> T? {
        if let match = view as? T, predicate(match) {
            return match
        }
        for subview in view.subviews {
            if let found = firstSubview(of: type, in: subview, where: predicate) {
                return found
            }
        }
        return nil
    }

    func click(_ view: NSView, at pointInView: NSPoint, count: Int = 1) {
        guard let testWindow = view.window else {
            XCTFail("Missing window for view")
            return
        }
        let windowPoint = view.convert(pointInView, to: nil)
        let now = ProcessInfo.processInfo.systemUptime

        for clickCount in 1 ... count {
            let timestamp = now + TimeInterval(clickCount - 1) * 0.05
            if let mouseDown = NSEvent.mouseEvent(
                with: .leftMouseDown,
                location: windowPoint,
                modifierFlags: [],
                timestamp: timestamp,
                windowNumber: testWindow.windowNumber,
                context: nil,
                eventNumber: clickCount * 2 - 1,
                clickCount: clickCount,
                pressure: 1
            ) {
                testWindow.sendEvent(mouseDown)
            }
            if let mouseUp = NSEvent.mouseEvent(
                with: .leftMouseUp,
                location: windowPoint,
                modifierFlags: [],
                timestamp: timestamp + 0.01,
                windowNumber: testWindow.windowNumber,
                context: nil,
                eventNumber: clickCount * 2,
                clickCount: clickCount,
                pressure: 0
            ) {
                testWindow.sendEvent(mouseUp)
            }
        }
        pumpRunLoop()
    }

    func doubleClick(_ view: NSView, at pointInView: NSPoint) {
        click(view, at: pointInView, count: 2)
    }

    func edit(_ textField: NSTextField, to newText: String) {
        textField.stringValue = newText
        NotificationCenter.default.post(name: NSControl.textDidChangeNotification, object: textField)
        pumpRunLoop(for: 0.02)
    }

    func submit(_ textField: NSTextField) {
        if let action = textField.action {
            NSApp.sendAction(action, to: textField.target, from: textField)
        }
        pumpRunLoop()
    }
}
