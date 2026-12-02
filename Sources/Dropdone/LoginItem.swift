import ServiceManagement

/// Starts the app when you log in, using the system's login item list.
enum LoginItem {
    struct Service {
        var status: () -> SMAppService.Status
        var register: () throws -> Void
        var unregister: () throws -> Void
        var openSettings: () -> Void

        static let live = Service(
            status: { SMAppService.mainApp.status },
            register: { try SMAppService.mainApp.register() },
            unregister: { try SMAppService.mainApp.unregister() },
            openSettings: { SMAppService.openSystemSettingsLoginItems() }
        )
    }

    static var isEnabled: Bool {
        isEnabled(using: .live)
    }

    static func isEnabled(using service: Service) -> Bool {
        service.status() == .enabled
    }

    static func set(_ enabled: Bool, using service: Service = .live) {
        guard enabled else {
            do {
                try service.unregister()
            } catch {
                print("Could not change the login item: \(error)")
            }
            return
        }

        // Already registered and waiting on the user, so go straight to Login Items.
        if service.status() == .requiresApproval {
            service.openSettings()
            return
        }

        do {
            try service.register()
        } catch {
            // register() throws when the user has not approved the item yet.
            if service.status() != .requiresApproval {
                print("Could not change the login item: \(error)")
                return
            }
        }

        if service.status() == .requiresApproval {
            service.openSettings()
        }
    }
}
