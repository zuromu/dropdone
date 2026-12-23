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

    // MARK: - Hosting and interaction helpers

    private func hostView(for store: Store) -> NSHostingView<ContentView> {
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

    private func pumpRunLoop(for duration: TimeInterval = 0.05) {
        RunLoop.main.run(until: Date().addingTimeInterval(duration))
    }

    private func waitUntil(timeout: TimeInterval = 5, condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return true
            }
            pumpRunLoop(for: 0.02)
        }
        return condition()
    }

    private func waitForRowView(at row: Int, in root: NSView) -> NSTableRowView? {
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

    private func waitForTextField(in root: NSView) -> NSTextField? {
        var found: NSTextField?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            found = editableTextField(in: root)
            return found != nil
        }
        return found
    }

    private func editableTextField(in root: NSView) -> NSTextField? {
        firstSubview(of: NSTextField.self, in: root) { $0.isEditable }
    }

    private func firstSubview<T: NSView>(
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

    /// Returns how many seconds it took to send the clicks.
    @discardableResult
    private func click(_ view: NSView, at pointInView: NSPoint, count: Int = 1) -> TimeInterval {
        guard let testWindow = view.window else {
            XCTFail("Missing window for view")
            return 0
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
        let duration = ProcessInfo.processInfo.systemUptime - now
        pumpRunLoop()
        return duration
    }

    /// SwiftUI times the gap between the clicks itself, so on a busy Mac a slow pair counts as two single clicks.
    /// Only a slow pair is sent again, so a double click that really does nothing still fails the test.
    private func doubleClick(_ row: NSView, at pointInRow: NSPoint) {
        for _ in 1 ... 10 {
            let duration = click(row, at: pointInRow, count: 2)
            let opened = waitUntil(timeout: 1) { self.editableTextField(in: row) != nil }
            if opened || duration < 0.1 { return }
        }
    }

    private func edit(_ textField: NSTextField, to newText: String) {
        textField.stringValue = newText
        NotificationCenter.default.post(name: NSControl.textDidChangeNotification, object: textField)
        pumpRunLoop(for: 0.02)
    }

    private func submit(_ textField: NSTextField) {
        if let action = textField.action {
            NSApp.sendAction(action, to: textField.target, from: textField)
        }
        pumpRunLoop()
    }
}

/// Kept in an extension so the class body stays under the lint length limit.
extension ContentViewUITests {
    func testEscapeSavesRenameInProgress() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Buy milk")

        let host = hostView(for: store)
        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))

        let textField = try XCTUnwrap(waitForTextField(in: host))
        edit(textField, to: "Buy oat milk")
        pressEscape(in: textField)

        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Buy oat milk"] })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host) == nil })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Buy oat milk"])
    }

    func testClearAsksForSecondClickBeforeDeletingHistory() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        store.toggle(store.add(title: "Buy milk"))
        store.toggle(store.add(title: "Call mom"))
        store.add(title: "Still to do")
        XCTAssertEqual(store.history.count, 2)

        let host = hostView(for: store)
        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        click(host, at: NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY))
        XCTAssertTrue(waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == 2 })

        let clearPoint = NSPoint(x: 24, y: menuFrame.midY)
        click(host, at: clearPoint)
        pumpRunLoop(for: 0.3)
        XCTAssertEqual(store.history.count, 2)
        XCTAssertEqual(Store(fileURL: fileURL).items.count, 3)

        click(host, at: clearPoint)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
        XCTAssertEqual(store.items.map(\.title), ["Still to do"])
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Still to do"])
    }

    func testAddSavesRenameInProgressAndOpensNewItem() throws {
        let store = Store(fileURL: fileURL)
        store.add(title: "Buy milk")

        let host = hostView(for: store)
        let rowView = try XCTUnwrap(waitForRowView(at: 0, in: host))
        doubleClick(rowView, at: NSPoint(x: rowView.bounds.midX, y: rowView.bounds.midY))
        try edit(XCTUnwrap(waitForTextField(in: host)), to: "Buy oat milk")

        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        // This is the gap between the plus and the word, which has to work too.
        click(host, at: NSPoint(x: 24, y: moreMenu.convert(moreMenu.bounds, to: host).midY))
        XCTAssertTrue(waitUntil { store.items.map(\.title) == ["Buy oat milk", ""] })
        XCTAssertTrue(waitUntil { self.editableTextField(in: host)?.stringValue == "" })
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Buy oat milk"])
    }

    func testClosingPanelSavesNewItemInProgress() throws {
        let store = Store(fileURL: fileURL)
        let anchor = hostView(for: store)
        let popover = NSPopover()
        popover.behavior = .applicationDefined
        popover.animates = false
        let controller = NSHostingController(rootView: ContentView(store: store))
        popover.contentViewController = controller
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        controller.view.window?.alphaValue = 0
        pumpRunLoop()

        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: controller.view))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: controller.view)
        click(controller.view, at: NSPoint(x: 24, y: menuFrame.midY))
        try edit(XCTUnwrap(waitForTextField(in: controller.view)), to: "Buy milk")
        XCTAssertEqual(editableTextField(in: controller.view)?.stringValue, "Buy milk")
        popover.performClose(nil)
        pumpRunLoop(for: 0.5)

        XCTAssertTrue(waitUntil { self.editableTextField(in: controller.view) == nil })
        XCTAssertEqual(store.items.map(\.title), ["Buy milk"])
        XCTAssertEqual(Store(fileURL: fileURL).items.map(\.title), ["Buy milk"])
    }

    private func pressEscape(in textField: NSTextField) {
        guard let testWindow = textField.window,
              let escape = NSEvent.keyEvent(
                  with: .keyDown,
                  location: .zero,
                  modifierFlags: [],
                  timestamp: ProcessInfo.processInfo.systemUptime,
                  windowNumber: testWindow.windowNumber,
                  context: nil,
                  characters: "\u{1b}",
                  charactersIgnoringModifiers: "\u{1b}",
                  isARepeat: false,
                  keyCode: 53
              )
        else {
            XCTFail("Could not send Escape")
            return
        }
        testWindow.sendEvent(escape)
        pumpRunLoop()
    }
}
