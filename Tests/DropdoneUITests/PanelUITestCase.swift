import AppKit
import SwiftUI
import XCTest

@MainActor
class PanelUITestCase: XCTestCase {
    private static var nextEventNumber = 1

    var fileURL: URL!
    var window: NSWindow?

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

    func hostView(for store: Store, height: CGFloat = 320) -> NSHostingView<ContentView> {
        let hostingView = NSHostingView(rootView: ContentView(store: store))
        hostingView.frame = NSRect(x: 0, y: 0, width: 320, height: height)

        let testWindow = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 320, height: height),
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

    func writeSavedItems(_ items: [Item]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try JSONEncoder().encode(items).write(to: fileURL)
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

    func waitForTableRowCount(_ count: Int, in root: NSView) -> Bool {
        waitUntil {
            root.window?.layoutIfNeeded()
            let tables = allSubviews(of: NSTableView.self, in: root)
            return tables.count == 1 && tables[0].numberOfRows == count
        }
    }

    func waitForRowView(at row: Int, in root: NSView) -> NSTableRowView? {
        var found: NSTableRowView?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            root.window?.displayIfNeeded()
            let tables = allSubviews(of: NSTableView.self, in: root)
            guard tables.count == 1,
                  let tableView = tables.first,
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

    func waitForTextField(
        in root: NSView,
        matching predicate: (NSTextField) -> Bool = { _ in true }
    ) -> NSTextField? {
        var found: NSTextField?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            found = firstSubview(of: NSTextField.self, in: root) { $0.isEditable && predicate($0) }
            return found != nil
        }
        return found
    }

    func editableTextField(in root: NSView) -> NSTextField? {
        firstSubview(of: NSTextField.self, in: root) { $0.isEditable }
    }

    func waitForMoreMenu(in root: NSView) -> NSPopUpButton? {
        var found: NSPopUpButton?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            found = firstSubview(of: NSPopUpButton.self, in: root)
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

    func allSubviews<T: NSView>(
        of type: T.Type,
        in view: NSView,
        where predicate: (T) -> Bool = { _ in true }
    ) -> [T] {
        var matches: [T] = []
        if let match = view as? T, predicate(match) {
            matches.append(match)
        }
        for subview in view.subviews {
            matches.append(contentsOf: allSubviews(of: type, in: subview, where: predicate))
        }
        return matches
    }

    /// Clicks the "Add" button in the leading footer slot (hitting the "Add" label text, not the icon gap).
    func clickAddButton(in root: NSView, file: StaticString = #filePath, line: UInt = #line) {
        guard let moreMenu = waitForMoreMenu(in: root) else {
            XCTFail("More options menu not found", file: file, line: line)
            return
        }
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: root)
        click(root, at: NSPoint(x: 42, y: menuFrame.midY))
    }

    /// Clicks the "Clear" / "Clear all?" button in the leading footer slot.
    func clickClearButton(in root: NSView, file: StaticString = #filePath, line: UInt = #line) {
        guard let moreMenu = waitForMoreMenu(in: root) else {
            XCTFail("More options menu not found", file: file, line: line)
            return
        }
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: root)
        click(root, at: NSPoint(x: 26, y: menuFrame.midY))
    }

    /// Clicks the History / Back toggle button and waits for the list transition to finish.
    func clickHistoryToggle(in root: NSView, file: StaticString = #filePath, line: UInt = #line) {
        guard let moreMenu = waitForMoreMenu(in: root) else {
            XCTFail("More options menu not found", file: file, line: line)
            return
        }
        var previousTable: NSTableView?
        _ = waitUntil {
            root.window?.layoutIfNeeded()
            previousTable = firstSubview(of: NSTableView.self, in: root)
            return previousTable != nil
        }
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: root)
        // Footer uses 16pt spacing before the menu, so minX - 30 hits both History and Back.
        click(root, at: NSPoint(x: menuFrame.minX - 30, y: menuFrame.midY))
        XCTAssertTrue(
            waitUntil {
                root.window?.layoutIfNeeded()
                let tables = allSubviews(of: NSTableView.self, in: root)
                return tables.count == 1 && tables[0] !== previousTable
            },
            "Timed out waiting for list transition after toggling History",
            file: file,
            line: line
        )
    }

    /// Clicks the checkbox circle on the left side of an ItemRow.
    func clickCheckbox(in rowView: NSTableRowView) {
        // ItemRow has 12pt horizontal padding (inside the list's 12pt horizontal content margins),
        // followed by a ~18pt title3 circle icon.
        click(rowView, at: NSPoint(x: 33, y: rowView.bounds.midY))
    }

    /// Clicks the restore arrow button on the left side of a HistoryView row.
    func clickRestoreButton(in rowView: NSTableRowView) {
        let cellMinX = firstSubview(of: NSTableCellView.self, in: rowView)?.frame.minX ?? 8
        // HistoryView starts each row with an ~18pt title3 restore icon at the cell's leading edge.
        click(rowView, at: NSPoint(x: cellMinX + 9, y: rowView.bounds.midY))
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
            let downNumber = Self.nextEventNumber
            Self.nextEventNumber += 1
            if let mouseDown = NSEvent.mouseEvent(
                with: .leftMouseDown,
                location: windowPoint,
                modifierFlags: [],
                timestamp: timestamp,
                windowNumber: testWindow.windowNumber,
                context: nil,
                eventNumber: downNumber,
                clickCount: clickCount,
                pressure: 1
            ) {
                testWindow.sendEvent(mouseDown)
            }
            let upNumber = Self.nextEventNumber
            Self.nextEventNumber += 1
            if let mouseUp = NSEvent.mouseEvent(
                with: .leftMouseUp,
                location: windowPoint,
                modifierFlags: [],
                timestamp: timestamp + 0.01,
                windowNumber: testWindow.windowNumber,
                context: nil,
                eventNumber: upNumber,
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
