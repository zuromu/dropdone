import AppKit
import SwiftUI
import XCTest

/// The panel follows the number of rows. Heights are compared with each other, so a new row size does not matter here.
extension ContentViewUITests {
    func testPanelKeepsItsHeightForShortLists() {
        let empty = panelHeight(openItems: 0)
        XCTAssertGreaterThan(empty, 0)
        XCTAssertEqual(panelHeight(openItems: 1), empty)
        XCTAssertEqual(panelHeight(openItems: 3), empty)
    }

    func testPanelGrowsWithTheListUpToALimit() {
        let short = panelHeight(openItems: 3)
        let medium = panelHeight(openItems: 5)
        let long = panelHeight(openItems: 20)

        XCTAssertGreaterThan(medium, short)
        XCTAssertGreaterThan(long, medium)
        XCTAssertEqual(panelHeight(openItems: 30), long)
    }

    func testPanelHeightFollowsHistoryWhileHistoryIsShown() throws {
        let sixRows = panelHeight(openItems: 6)
        let store = Store(fileURL: fileURL, archiveDelay: 0)
        for number in 1 ... 6 {
            store.toggle(store.add(title: "Done \(number)"))
        }
        XCTAssertEqual(store.history.count, 6)

        let host = hostView(for: store)
        XCTAssertLessThan(host.fittingSize.height, sixRows)

        let moreMenu = try XCTUnwrap(firstSubview(of: NSPopUpButton.self, in: host))
        let menuFrame = moreMenu.convert(moreMenu.bounds, to: host)
        click(host, at: NSPoint(x: menuFrame.minX - 36, y: menuFrame.midY))

        // The exact height, because the two views can be stacked for a moment while they swap.
        XCTAssertTrue(waitUntil { host.fittingSize.height == sixRows })
    }

    private func panelHeight(openItems count: Int) -> CGFloat {
        let store = Store(fileURL: fileURL.deletingLastPathComponent().appendingPathComponent("\(count).json"))
        for number in 0 ..< count {
            store.add(title: "Item \(number)")
        }
        return NSHostingView(rootView: ContentView(store: store)).fittingSize.height
    }
}
