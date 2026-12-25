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

    func testClosingPanelCancelsClearConfirmation() throws {
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        store.toggle(store.add(title: "Buy milk"))
        store.toggle(store.add(title: "Call mom"))
        store.add(title: "Still to do")

        // The app keeps one popover and shows it again, so do the same here.
        let anchor = hostView(for: store)
        let popover = NSPopover()
        popover.behavior = .applicationDefined
        popover.animates = false
        let controller = NSHostingController(rootView: ContentView(store: store))
        popover.contentViewController = controller
        addTeardownBlock { @MainActor in popover.close() }
        let host = controller.view

        show(popover, from: anchor)
        try click(host, at: steadyFooterPoints(in: host).history)
        XCTAssertTrue(waitForRows(2, in: host))
        try click(host, at: steadyFooterPoints(in: host).clear)

        popover.performClose(nil)
        XCTAssertTrue(waitUntil { !popover.isShown && host.window?.isVisible != true })

        // The panel opens on History again.
        show(popover, from: anchor)
        XCTAssertTrue(waitForRows(2, in: host))
        try assertClearAsksAgain(in: host, at: steadyFooterPoints(in: host).clear, store: store)
        XCTAssertEqual(store.items.map(\.title), ["Still to do"])
    }

    private func show(_ popover: NSPopover, from anchor: NSView) {
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        popover.contentViewController?.view.window?.alphaValue = 0
    }

    /// The panel is still laying itself out just after it opens, so wait until the footer stops moving.
    private func steadyFooterPoints(in host: NSView) throws -> (history: NSPoint, clear: NSPoint) {
        var last: NSPoint?
        XCTAssertTrue(waitUntil {
            host.window?.layoutIfNeeded()
            let point = try? self.footerPoints(in: host).history
            defer { last = point }
            return point != nil && point == last
        })
        return try footerPoints(in: host)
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
