import AppKit
import SwiftUI
import XCTest

@MainActor
final class LongListAddUITests: XCTestCase {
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

    func testAddOnLongListScrollsToNewEditableRowAndSavesTitle() throws {
        let store = makeLongStore()
        let host = hostView(for: store)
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

        let host = hostView(for: store)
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
        let host = hostView(for: store)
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
        let host = hostView(for: store)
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
        let host = hostView(for: store)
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
        let host = hostView(for: store)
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
        let host = hostView(for: store)
        let firstRow = try XCTUnwrap(waitForRowView(at: 0, in: host))
        click(firstRow, at: NSPoint(x: firstRow.bounds.midX, y: firstRow.bounds.midY), count: 2)

        let firstField = try XCTUnwrap(waitForTextField(in: host))
        edit(firstField, to: "Item 1 updated")

        try click(host, at: addButtonPoint(in: host))

        XCTAssertTrue(waitUntil { store.items.first?.title == "Item 1 updated" })
        let newField = try XCTUnwrap(waitForTextField(in: host, matching: ""))
        edit(newField, to: "Item 21")
        submit(newField)

        XCTAssertTrue(waitUntil { store.items.count == 21 && store.items.last?.title == "Item 21" })
        let reloaded = Store(fileURL: fileURL)
        XCTAssertEqual(reloaded.items.first?.title, "Item 1 updated")
        XCTAssertEqual(reloaded.items.last?.title, "Item 21")
    }

    func testAddThenTypeAndOpenHistorySavesNewItem() throws {
        let store = makeLongStore()
        let host = hostView(for: store)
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

    func hostView(for store: Store) -> NSHostingView<ContentView> {
        let hostingView = NSHostingView(rootView: ContentView(store: store))
        hostingView.frame = NSRect(x: 0, y: 0, width: 320, height: 408)

        let testWindow = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 320, height: 408),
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

    func waitForTextField(in root: NSView, matching value: String? = nil) -> NSTextField? {
        var found: NSTextField?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            found = firstSubview(of: NSTextField.self, in: root) {
                $0.isEditable && (value == nil || $0.stringValue == value)
            }
            return found != nil
        }
        return found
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

    func click(_ view: NSView, at pointInView: NSPoint, count: Int = 1, pump: Bool = true) {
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
        if pump {
            pumpRunLoop()
        }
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
