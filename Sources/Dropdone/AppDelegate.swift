import AppKit
import Observation
import SwiftUI

/// Owns the menu bar item and its panel, so the global shortcut can open and close it.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let store: Store
    private let popover = NSPopover()
    private var statusItem: NSStatusItem?

    override init() {
        Self.quitOlderCopies()
        store = Store()
        super.init()
    }

    /// After an update the old copy often still runs, and it would save its own list over this one.
    /// It gets time to save what you were typing, because the store reads the file right after this.
    private static func quitOlderCopies() {
        let current = NSRunningApplication.current
        let older = NSRunningApplication.runningApplications(withBundleIdentifier: current.bundleIdentifier ?? "")
            .filter { $0 != current && ($0.launchDate ?? .distantPast) < (current.launchDate ?? .now) }
        for copy in older {
            copy.terminate()
        }
        let deadline = Date.now.addingTimeInterval(3)
        while older.contains(where: { kill($0.processIdentifier, 0) == 0 }), Date.now < deadline {
            usleep(50000)
        }
    }

    func applicationDidFinishLaunching(_: Notification) {
        popover.behavior = .transient
        popover.delegate = self
        popover.contentViewController = NSHostingController(rootView: ContentView(store: store))

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Dropdone")
        item.button?.imagePosition = .imageLeading
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        statusItem = item

        updateCount()
        GlobalShortcut.register { [weak self] in self?.togglePanel() }
    }

    /// Shows how many items are left next to the icon, and runs again whenever that number changes.
    private func updateCount() {
        let count = withObservationTracking {
            store.remainingCount
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.updateCount()
            }
        }
        statusItem?.button?.title = count > 0 ? " \(count)" : ""
    }

    @objc private func togglePanel() {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    /// Gives the keyboard back to the app you came from. Without this Dropdone stays active with no window,
    /// and what you type next goes nowhere.
    func popoverDidClose(_: Notification) {
        // Not when the panel is open again already, or when a click has moved you to another app.
        guard !popover.isShown, NSApp.isActive else { return }
        NSApp.hide(nil)
    }

    /// Not hidden for longer than that, so the next press of the shortcut shows the panel as always.
    func applicationDidHide(_: Notification) {
        NSApp.unhideWithoutActivation()
    }
}
