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
        // macOS 26 and 27 indent the rows differently, so measure from the row's own content.
        let cell = table.convert(table.frameOfCell(atColumn: 0, row: 0), to: host)
        let restorePoint = NSPoint(x: cell.minX + 8, y: cell.midY)

        try sendQueuedClick(to: host, at: restorePoint, clickCount: 1)
        XCTAssertTrue(waitUntil { store.history.map(\.title) == ["Call mom"] && table.numberOfRows == 1 })
        // Let the row finish sliding up, so the next click lands on its arrow.
        pumpRunLoop(for: 0.5)

        // The next item has moved up under the pointer, and the second half of the double click lands on it.
        try sendQueuedClick(to: host, at: restorePoint, clickCount: 2)
        pumpRunLoop(for: 0.3)
        XCTAssertEqual(store.history.map(\.title), ["Call mom"])

        // A new click still puts it back.
        try sendQueuedClick(to: host, at: restorePoint, clickCount: 1)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
        XCTAssertEqual(Store(fileURL: fileURL).openItems.map(\.title), ["Call mom", "Buy milk"])
    }

    /// Sends one half of a double click on its own, which click(_:at:count:) cannot do.
    private func sendQueuedClick(to view: NSView, at point: NSPoint, clickCount: Int) throws {
        try sendClick(at: view.convert(point, to: nil), in: XCTUnwrap(view.window), clickCount: clickCount)
        pumpRunLoop()
    }

    func testOnlyAnItemFromAnotherYearShowsItsYear() throws {
        func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
            try XCTUnwrap(Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 9)))
        }
        let newYear = try date(2027, 1, 1)
        let dayBefore = try date(2026, 12, 31)

        XCTAssertTrue(dayBefore.formatted(HistoryView.format(for: dayBefore, now: newYear)).contains("2026"))
        XCTAssertFalse(dayBefore.formatted(HistoryView.format(for: dayBefore, now: dayBefore)).contains("2026"))
    }
}
