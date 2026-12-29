import AppKit
import XCTest

/// Kept apart so ContentViewUITests.swift stays under the lint length limit.
extension ContentViewUITests {
    func testVoiceOverActionRenamesItem() throws {
        turnOnVoiceOverSupport()
        let store = Store(fileURL: fileURL)
        store.add(title: "Buy milk")
        let host = hostView(for: store)

        let actions = try waitForActions(ofItemNamed: "Buy milk", in: host)
        let rename = try XCTUnwrap(actions.first { $0.name == "Rename" }, "Only found \(actions.map(\.name))")
        XCTAssertEqual(rename.handler?(), true)

        XCTAssertTrue(waitUntil {
            self.firstSubview(of: NSTextField.self, in: host) { $0.isEditable }?.stringValue == "Buy milk"
        })
    }

    func testVoiceOverDoesNotOfferRenameOnCheckedItem() throws {
        turnOnVoiceOverSupport()
        // A long undo time, so the row cannot leave the list during the test.
        let store = Store(fileURL: fileURL, archiveDelay: 60)
        store.toggle(store.add(title: "Buy milk"))
        let host = hostView(for: store)

        let actions = try waitForActions(ofItemNamed: "Buy milk", in: host)
        XCTAssertFalse(actions.contains { $0.name == "Rename" })
    }

    /// SwiftUI only describes its views once a tool like VoiceOver asks for it, and this is how one asks.
    private func turnOnVoiceOverSupport() {
        let voiceOver = NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface")
        let app: NSObject = NSApplication.shared
        app.accessibilitySetValue(true, forAttribute: voiceOver)
        addTeardownBlock { @MainActor in
            app.accessibilitySetValue(false, forAttribute: voiceOver)
        }
    }

    private func waitForActions(ofItemNamed name: String, in host: NSView) throws -> [NSAccessibilityCustomAction] {
        var title: AnyObject?
        _ = waitUntil {
            title = self.accessibilityElement(named: name, in: host)
            return title != nil
        }
        return try XCTUnwrap(title, "\(name) is not in the list").accessibilityCustomActions?() ?? []
    }

    /// Looks through the views too, because a list does not pass on the elements inside its rows.
    private func accessibilityElement(named name: String, in element: AnyObject) -> AnyObject? {
        let value: (() -> Any?)? = element.accessibilityValue
        if element.accessibilityLabel?() == name || value?() as? String == name {
            return element
        }
        let children = (element.accessibilityChildren?() ?? []) + ((element as? NSView)?.subviews ?? [])
        for child in children {
            if let found = accessibilityElement(named: name, in: child as AnyObject) {
                return found
            }
        }
        return nil
    }
}
