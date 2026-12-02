import AppKit
import SwiftUI
import XCTest

@MainActor
final class AppDelegateTests: XCTestCase {
    private var fileURL: URL!

    override func setUp() {
        super.setUp()
        NSApplication.shared.setActivationPolicy(.prohibited)
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("items.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        super.tearDown()
    }

    func testLaunchConfiguresPopoverStatusButtonAndShortcut() {
        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy()
        let delegate = AppDelegate(store: store, service: spy.service)

        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))

        XCTAssertEqual(delegate.popover.behavior, .transient)
        XCTAssertTrue(delegate.popover.contentViewController is NSHostingController<ContentView>)
        XCTAssertEqual(spy.button.image?.accessibilityDescription, "Dropdone")
        XCTAssertEqual(spy.button.imagePosition, .imageLeading)
        XCTAssertTrue(spy.button.target === delegate)
        XCTAssertEqual(spy.button.action, #selector(AppDelegate.togglePanel))
        XCTAssertEqual(spy.button.title, "")
        XCTAssertNotNil(spy.statusItemOwner)
        XCTAssertEqual(spy.registerShortcutCount, 1)
    }

    func testLaunchShowsInitialRemainingCountFromSavedItems() throws {
        let saved = [
            Item(title: "First"),
            Item(title: "Second"),
            Item(title: "Finished", isDone: true, completedAt: Date().addingTimeInterval(-60)),
        ]
        try writeSavedItems(saved)

        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy()
        let delegate = AppDelegate(store: store, service: spy.service)

        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))

        XCTAssertEqual(spy.button.title, " 2")
    }

    func testStatusButtonTitleTracksStoreChanges() async throws {
        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy()
        let delegate = AppDelegate(store: store, service: spy.service)

        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        XCTAssertEqual(spy.button.title, "")

        let first = store.add()
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(spy.button.title, "")

        store.rename(first, to: "Buy milk")
        try await waitForTitle(" 1", on: spy.button)

        let second = store.add(title: "Walk dog")
        try await waitForTitle(" 2", on: spy.button)

        store.toggle(first)
        try await waitForTitle(" 1", on: spy.button)

        store.toggle(first)
        try await waitForTitle(" 2", on: spy.button)

        store.delete(second)
        try await waitForTitle(" 1", on: spy.button)

        store.delete(first)
        try await waitForTitle("", on: spy.button)
    }

    func testStatusButtonTitleUpdatesWhenRestoringFromHistory() async throws {
        let saved = [Item(title: "Old task", isDone: true, completedAt: Date().addingTimeInterval(-60))]
        try writeSavedItems(saved)

        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy()
        let delegate = AppDelegate(store: store, service: spy.service)

        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        XCTAssertEqual(spy.button.title, "")

        store.toggle(store.history[0].id)
        try await waitForTitle(" 1", on: spy.button)
    }

    func testClickingStatusButtonOpensAndClosesPopover() throws {
        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy()
        let delegate = AppDelegate(store: store, service: spy.service)

        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))

        let action = try XCTUnwrap(spy.button.action)
        XCTAssertTrue(NSApp.sendAction(action, to: spy.button.target, from: spy.button))

        XCTAssertEqual(spy.showCalls.count, 1)
        XCTAssertTrue(spy.showCalls[0].popover === delegate.popover)
        XCTAssertEqual(spy.showCalls[0].bounds, spy.button.bounds)
        XCTAssertTrue(spy.showCalls[0].view === spy.button)
        XCTAssertEqual(spy.showCalls[0].edge, .minY)
        XCTAssertEqual(spy.activateCount, 1)
        XCTAssertEqual(spy.closeCalls.count, 0)

        XCTAssertTrue(NSApp.sendAction(action, to: spy.button.target, from: spy.button))

        XCTAssertEqual(spy.showCalls.count, 1)
        XCTAssertEqual(spy.activateCount, 1)
        XCTAssertEqual(spy.closeCalls.count, 1)
        XCTAssertTrue(spy.closeCalls[0] === delegate.popover)
    }

    func testGlobalShortcutOpensAndClosesPopover() throws {
        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy()
        let delegate = AppDelegate(store: store, service: spy.service)

        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))

        let triggerShortcut = try XCTUnwrap(spy.shortcutHandler)
        triggerShortcut()

        XCTAssertEqual(spy.showCalls.count, 1)
        XCTAssertEqual(spy.activateCount, 1)
        XCTAssertEqual(spy.closeCalls.count, 0)

        triggerShortcut()

        XCTAssertEqual(spy.showCalls.count, 1)
        XCTAssertEqual(spy.activateCount, 1)
        XCTAssertEqual(spy.closeCalls.count, 1)
    }

    func testTogglePanelBeforeLaunchOrWithoutButtonDoesNothing() {
        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy(returnsButton: false)
        let delegate = AppDelegate(store: store, service: spy.service)

        delegate.togglePanel()
        XCTAssertTrue(spy.showCalls.isEmpty)
        XCTAssertTrue(spy.closeCalls.isEmpty)
        XCTAssertEqual(spy.activateCount, 0)

        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        delegate.togglePanel()
        spy.shortcutHandler?()

        XCTAssertTrue(spy.showCalls.isEmpty)
        XCTAssertTrue(spy.closeCalls.isEmpty)
        XCTAssertEqual(spy.activateCount, 0)
    }

    func testDeallocatedDelegateIsNotRetainedByShortcutOrObservation() async throws {
        let store = Store(fileURL: fileURL)
        let spy = ServiceSpy()
        weak var weakDelegate: AppDelegate?

        do {
            let delegate = AppDelegate(store: store, service: spy.service)
            weakDelegate = delegate
            delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        }

        XCTAssertNil(weakDelegate)
        XCTAssertNil(spy.statusItemOwner)

        spy.shortcutHandler?()
        XCTAssertTrue(spy.showCalls.isEmpty)
        XCTAssertEqual(spy.activateCount, 0)

        store.add(title: "After release")
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(spy.button.title, "")
    }

    // MARK: - Helpers

    private func writeSavedItems(_ items: [Item]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try JSONEncoder().encode(items).write(to: fileURL)
    }

    private func waitForTitle(
        _ expected: String,
        on button: NSButton,
        timeout: Duration = .seconds(3),
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let deadline = ContinuousClock.now + timeout
        while button.title != expected, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(button.title, expected, file: file, line: line)
    }
}

@MainActor
private final class ServiceSpy {
    struct ShowCall {
        let popover: NSPopover
        let bounds: NSRect
        let view: NSView
        let edge: NSRectEdge
    }

    let button = NSButton(frame: NSRect(x: 0, y: 0, width: 28, height: 22))
    weak var statusItemOwner: AnyObject?
    private let returnsButton: Bool

    var isShown = false
    var showCalls: [ShowCall] = []
    var closeCalls: [NSPopover] = []
    var activateCount = 0
    var registerShortcutCount = 0
    var shortcutHandler: (@MainActor () -> Void)?

    init(returnsButton: Bool = true) {
        self.returnsButton = returnsButton
    }

    var service: AppDelegate.Service {
        AppDelegate.Service(
            makeStatusItem: { [weak self] in
                guard let self, returnsButton else { return (nil, nil) }
                let owner = NSObject()
                statusItemOwner = owner
                return (owner, button)
            },
            isPopoverShown: { [weak self] _ in
                self?.isShown ?? false
            },
            showPopover: { [weak self] popover, bounds, view, edge in
                self?.isShown = true
                self?.showCalls.append(ShowCall(popover: popover, bounds: bounds, view: view, edge: edge))
            },
            closePopover: { [weak self] popover in
                self?.isShown = false
                self?.closeCalls.append(popover)
            },
            activateApp: { [weak self] in
                self?.activateCount += 1
            },
            registerShortcut: { [weak self] onPress in
                self?.registerShortcutCount += 1
                self?.shortcutHandler = onPress
            }
        )
    }
}
