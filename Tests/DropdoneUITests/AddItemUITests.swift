import AppKit
import XCTest

/// Kept apart so ContentViewUITests.swift stays under the lint length limit.
extension ContentViewUITests {
    func testCommandNInLongListScrollsNewItemIntoView() throws {
        let store = Store(fileURL: fileURL)
        for number in 1 ... 20 {
            store.add(title: "Item \(number)")
        }

        let host = hostView(for: store)
        let window = try XCTUnwrap(host.window)
        // Tall enough for the longest list plus the buttons under it.
        window.setContentSize(NSSize(width: 320, height: 420))
        XCTAssertTrue(waitUntil { self.firstSubview(of: NSTableView.self, in: host)?.numberOfRows == 20 })
        let table = try XCTUnwrap(firstSubview(of: NSTableView.self, in: host))
        XCTAssertFalse(table.visibleRect.contains(table.rect(ofRow: 19)))

        let commandN = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "n",
            charactersIgnoringModifiers: "n",
            isARepeat: false,
            keyCode: 45
        ))
        XCTAssertTrue(window.performKeyEquivalent(with: commandN))

        XCTAssertTrue(waitUntil { store.items.count == 21 && table.numberOfRows == 21 })
        XCTAssertTrue(waitUntil { table.visibleRect.contains(table.rect(ofRow: 20)) })
        // The new row is the one being typed in, not just visible.
        XCTAssertTrue(waitUntil {
            guard let field = self.firstSubview(of: NSTextField.self, in: host, where: { $0.isEditable })
            else { return false }
            return field.stringValue.isEmpty && table.row(for: field) == 20
        })
    }
}
