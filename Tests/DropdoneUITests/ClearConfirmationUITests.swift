import AppKit
import SwiftUI
import XCTest

/// Clear deletes for good, so an old "Clear all?" must not stay armed.
extension ContentViewUITests {
    func testGoingBackCancelsClearConfirmation() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        store.toggle(store.add(title: "Buy milk"))
        store.toggle(store.add(title: "Call mom"))
        store.add(title: "Still to do")

        let host = hostView(for: store)
        let points = try footerPoints(in: host)
        click(host, at: points.history)
        XCTAssertTrue(waitForRows(2, in: host))
        click(host, at: points.clear)

        // Back is in the same place as History.
        click(host, at: points.history)
        XCTAssertTrue(waitForRows(1, in: host))
        click(host, at: points.history)
        XCTAssertTrue(waitForRows(2, in: host))

        assertClearAsksAgain(in: host, at: points.clear, store: store)
    }

    func testHistoryChangeCancelsClearConfirmation() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        store.toggle(store.add(title: "Buy milk"))
        let open = store.add(title: "Call mom")

        let host = hostView(for: store)
        let points = try footerPoints(in: host)
        click(host, at: points.history)
        XCTAssertTrue(waitForRows(1, in: host))
        click(host, at: points.clear)

        // Another item finishes while "Clear all?" is showing.
        store.toggle(open)
        XCTAssertTrue(waitForRows(2, in: host))

        assertClearAsksAgain(in: host, at: points.clear, store: store)
    }

    private func footerPoints(in host: NSView) throws -> (history: NSPoint, clear: NSPoint) {
        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        return (NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY), NSPoint(x: 24, y: menuFrame.midY))
    }

    private func waitForRows(_ count: Int, in host: NSView) -> Bool {
        waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == count }
    }

    /// The first click only asks. The second one clears, which shows that the clicks reach the button.
    private func assertClearAsksAgain(in host: NSView, at point: NSPoint, store: Store) {
        click(host, at: point)
        pumpRunLoop(for: 0.3)
        XCTAssertEqual(store.history.count, 2)

        click(host, at: point)
        XCTAssertTrue(waitUntil { store.history.isEmpty })
    }
}
