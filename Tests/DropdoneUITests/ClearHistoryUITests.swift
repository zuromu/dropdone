import AppKit
import XCTest

/// Kept apart so ContentViewUITests.swift stays under the lint length limit.
extension ContentViewUITests {
    func testDoubleClickOnClearDoesNotDeleteHistory() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        store.toggle(store.add(title: "Buy milk"))

        let host = hostView(for: store)
        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        click(host, at: NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY))
        XCTAssertTrue(waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == 1 })

        let clearPoint = NSPoint(x: 24, y: menuFrame.midY)
        click(host, at: clearPoint, count: 2)
        pumpRunLoop(for: 0.3)
        XCTAssertEqual(store.history.map(\.title), ["Buy milk"])

        // The double click only asked, so one more click clears.
        click(host, at: clearPoint)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
        XCTAssertTrue(Store(fileURL: fileURL).items.isEmpty)
    }

    func testSlowClickOnClearAllDeletesHistory() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        store.toggle(store.add(title: "Buy milk"))

        let host = hostView(for: store)
        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        click(host, at: NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY))
        XCTAssertTrue(waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == 1 })
        let clearPoint = NSPoint(x: 24, y: menuFrame.midY)
        click(host, at: clearPoint)
        XCTAssertEqual(store.history.count, 1)

        // Holding the button down for a while makes macOS report the release with a click count of 0.
        for (type, clickCount) in [(NSEvent.EventType.leftMouseDown, 1), (.leftMouseUp, 0)] {
            try send(XCTUnwrap(NSEvent.mouseEvent(
                with: type,
                location: host.convert(clearPoint, to: nil),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: XCTUnwrap(host.window).windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: clickCount,
                pressure: 0
            )))
        }
        XCTAssertTrue(waitUntil { store.history.isEmpty })
    }

    /// Goes through the app's event queue like a real click, so the views can read it as the current event.
    func send(_ event: NSEvent) {
        NSApp.postEvent(event, atStart: true)
        guard let queued = NSApp.nextEvent(
            matching: NSEvent.EventTypeMask(rawValue: 1 << event.type.rawValue),
            until: nil,
            inMode: .default,
            dequeue: true
        ) else {
            XCTFail("Could not send the click")
            return
        }
        NSApp.sendEvent(queued)
    }
}
