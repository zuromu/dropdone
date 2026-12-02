import AppKit
import Observation
import SwiftUI

/// Owns the menu bar item and its panel, so the global shortcut can open and close it.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    struct Service {
        var makeStatusItem: @MainActor () -> (owner: AnyObject?, button: NSButton?)
        var isPopoverShown: @MainActor (NSPopover) -> Bool
        var showPopover: @MainActor (NSPopover, NSRect, NSView, NSRectEdge) -> Void
        var closePopover: @MainActor (NSPopover) -> Void
        var activateApp: @MainActor () -> Void
        var registerShortcut: @MainActor (@escaping @MainActor () -> Void) -> Void

        static let live = Service(
            makeStatusItem: {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                return (item, item.button)
            },
            isPopoverShown: { $0.isShown },
            showPopover: { popover, bounds, view, edge in
                popover.show(relativeTo: bounds, of: view, preferredEdge: edge)
            },
            closePopover: { $0.performClose(nil) },
            activateApp: { NSApp.activate(ignoringOtherApps: true) },
            registerShortcut: { onPress in
                GlobalShortcut.register(onPress: onPress)
            }
        )
    }

    private let store: Store
    private let service: Service
    let popover = NSPopover()
    private var statusItemOwner: AnyObject?
    private var statusButton: NSButton?

    override convenience init() {
        self.init(store: Store(), service: .live)
    }

    init(store: Store, service: Service = .live) {
        self.store = store
        self.service = service
        super.init()
    }

    func applicationDidFinishLaunching(_: Notification) {
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: ContentView(store: store))

        let (owner, button) = service.makeStatusItem()
        button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Dropdone")
        button?.imagePosition = .imageLeading
        button?.target = self
        button?.action = #selector(togglePanel)
        statusItemOwner = owner
        statusButton = button

        updateCount()
        service.registerShortcut { [weak self] in self?.togglePanel() }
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
        statusButton?.title = count > 0 ? " \(count)" : ""
    }

    @objc func togglePanel() {
        guard let button = statusButton else { return }
        if service.isPopoverShown(popover) {
            service.closePopover(popover)
        } else {
            service.showPopover(popover, button.bounds, button, .minY)
            service.activateApp()
        }
    }
}
