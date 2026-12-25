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
        try sendClick(at: host.convert(clearPoint, to: nil), in: XCTUnwrap(host.window), clickCount: 1, upCount: 0)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
    }

    /// Goes through the app's event queue like a real click, so the views can read it as the current event.
    /// The release is queued before the press is handled, because a list can wait for it while handling the press.
    func sendClick(
        at point: NSPoint,
        in window: NSWindow,
        clickCount: Int,
        upCount: Int? = nil,
        timestamp: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) {
        func event(_ type: NSEvent.EventType, count: Int, after delay: TimeInterval) -> NSEvent? {
            NSEvent.mouseEvent(
                with: type,
                location: point,
                modifierFlags: [],
                timestamp: timestamp + delay,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: count,
                pressure: type == .leftMouseDown ? 1 : 0
            )
        }
        guard let mouseDown = event(.leftMouseDown, count: clickCount, after: 0),
              let mouseUp = event(.leftMouseUp, count: upCount ?? clickCount, after: 0.01)
        else {
            XCTFail("Could not make the click")
            return
        }
        NSApp.postEvent(mouseUp, atStart: true)
        NSApp.postEvent(mouseDown, atStart: true)
        guard let press = nextQueuedEvent(.leftMouseDown) else {
            XCTFail("Could not send the click")
            return
        }
        NSApp.sendEvent(press)
        // Nothing is left here when a list has already taken the release.
        if let release = nextQueuedEvent(.leftMouseUp) {
            NSApp.sendEvent(release)
        }
    }

    private func nextQueuedEvent(_ mask: NSEvent.EventTypeMask) -> NSEvent? {
        NSApp.nextEvent(matching: mask, until: .distantPast, inMode: .default, dequeue: true)
    }
}
