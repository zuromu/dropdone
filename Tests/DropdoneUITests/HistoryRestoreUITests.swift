import AppKit
import XCTest

/// Kept apart so ContentViewUITests.swift stays under the lint length limit.
extension ContentViewUITests {
    func testDoubleClickOnRestorePutsBackOnlyOneItem() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        store.toggle(store.add(title: "Call mom"))
        store.toggle(store.add(title: "Buy milk"))
        XCTAssertEqual(store.history.map(\.title), ["Buy milk", "Call mom"])

        let host = hostView(for: store)
        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        click(host, at: NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY))
        XCTAssertTrue(waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == 2 })
        let table = try XCTUnwrap(firstSubview(of: NSTableView.self, in: host))
        let restorePoint = NSPoint(x: 24, y: table.convert(table.rect(ofRow: 0), to: host).midY)

        try sendQueuedClick(to: host, at: restorePoint, clickCount: 1)
        XCTAssertTrue(waitUntil { store.history.map(\.title) == ["Call mom"] && table.numberOfRows == 1 })

        // The next item has moved up under the pointer, and the second half of the double click lands on it.
        try sendQueuedClick(to: host, at: restorePoint, clickCount: 2)
        pumpRunLoop(for: 0.3)
        XCTAssertEqual(store.history.map(\.title), ["Call mom"])

        // A new click still puts it back.
        try sendQueuedClick(to: host, at: restorePoint, clickCount: 1)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
        XCTAssertEqual(Store(fileURL: fileURL).openItems.map(\.title), ["Call mom", "Buy milk"])
    }

    /// Goes through the app's event queue like a real click, so the views can read it as the current event.
    private func sendQueuedClick(to view: NSView, at point: NSPoint, clickCount: Int) throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(
                with: type,
                location: view.convert(point, to: nil),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: XCTUnwrap(view.window).windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: clickCount,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
            NSApp.postEvent(event, atStart: true)
            let queued = NSApp.nextEvent(
                matching: NSEvent.EventTypeMask(rawValue: 1 << type.rawValue),
                until: nil,
                inMode: .default,
                dequeue: true
            )
            try NSApp.sendEvent(XCTUnwrap(queued))
        }
        pumpRunLoop()
    }
}
