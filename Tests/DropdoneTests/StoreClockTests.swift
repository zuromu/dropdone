import XCTest

/// The undo time of a checked item when the clock changes or other items change.
final class StoreClockTests: XCTestCase {
    private var fileURL: URL!
    private var current: Date!
    private var store: Store!

    override func setUp() {
        super.setUp()
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
        current = Date()
        store = Store(fileURL: fileURL, archiveDelay: 5, now: { [unowned self] in current })
    }

    override func tearDown() {
        store = nil
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        super.tearDown()
    }

    func testCheckingAgainAfterClockWentBackGivesFullUndoTime() {
        let id = store.add(title: "checked twice")
        let other = store.add(title: "other")
        store.toggle(id)

        // The Mac's clock is set back an hour, and deleting another item restarts the undo time.
        current.addTimeInterval(-3600)
        store.delete(other)

        // Unchecked and checked again 4 seconds later, so the undo time counts from here.
        current.addTimeInterval(4)
        store.toggle(id)
        store.toggle(id)

        XCTAssertFalse(store.isArchived(store.items[0], at: current.addingTimeInterval(4)))
        XCTAssertTrue(store.isArchived(store.items[0], at: current.addingTimeInterval(5)))
    }

    func testCheckingAnotherItemAfterClockWentBackRestartsUndoTime() {
        let first = store.add(title: "first")
        let second = store.add(title: "second")
        store.toggle(first)

        // Without a restart the first item would stay on the list for an hour.
        current.addTimeInterval(-3600)
        store.toggle(second)

        XCTAssertFalse(store.isArchived(store.items[0], at: current.addingTimeInterval(4)))
        XCTAssertTrue(store.isArchived(store.items[0], at: current.addingTimeInterval(5)))
    }

    func testClearingNameMovesItemToHistoryWhenItsUndoTimeIsOver() {
        let checked = store.add(title: "checked")
        let unnamed = store.add()
        store.toggle(checked)

        current.addTimeInterval(5)
        store.rename(unnamed, to: "")

        XCTAssertTrue(store.openItems.isEmpty)
        XCTAssertEqual(store.history.map(\.title), ["checked"])
    }
}
