import Carbon.HIToolbox

/// Opens and closes the panel from any app with Control-Option-D.
@MainActor
enum GlobalShortcut {
    static let keyCode = UInt32(kVK_ANSI_D)
    static let modifiers = UInt32(controlKey | optionKey)
    static let signature = OSType(0x4452_4F50) // "DROP"
    static let hotKeyID: UInt32 = 1

    struct Service {
        var registerHotKey: @MainActor (UInt32, UInt32, EventHotKeyID) -> (OSStatus, EventHotKeyRef?)
        var unregisterHotKey: @MainActor (EventHotKeyRef?) -> Void
        var installHandler: @MainActor (@escaping @MainActor () -> Void) -> OSStatus

        static let live = Service(
            registerHotKey: { keyCode, modifiers, id in
                var ref: EventHotKeyRef?
                let status = RegisterEventHotKey(
                    keyCode, modifiers, id, GetApplicationEventTarget(), 0, &ref
                )
                return (status, ref)
            },
            unregisterHotKey: { ref in
                UnregisterEventHotKey(ref)
            },
            installHandler: { onPress in
                liveOnPress = onPress
                var eventType = EventTypeSpec(
                    eventClass: OSType(kEventClassKeyboard),
                    eventKind: UInt32(kEventHotKeyPressed)
                )
                let status = InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                    Task { @MainActor in
                        GlobalShortcut.liveOnPress?()
                    }
                    return noErr
                }, 1, &eventType, nil, nil)
                if status != noErr {
                    liveOnPress = nil
                }
                return status
            }
        )
    }

    private static var liveOnPress: (@MainActor () -> Void)?
    private static let shared = Registrar(service: .live)

    static func register(onPress: @escaping @MainActor () -> Void) {
        shared.register(onPress: onPress)
    }

    @MainActor
    final class Registrar {
        private let service: Service
        private var hotKey: EventHotKeyRef?
        private var onPress: (@MainActor () -> Void)?

        init(service: Service = .live) {
            self.service = service
        }

        var isRegistered: Bool {
            hotKey != nil
        }

        func register(onPress: @escaping @MainActor () -> Void) {
            guard hotKey == nil else { return }

            let id = EventHotKeyID(signature: GlobalShortcut.signature, id: GlobalShortcut.hotKeyID)
            let (status, registeredHotKey) = service.registerHotKey(
                GlobalShortcut.keyCode, GlobalShortcut.modifiers, id
            )
            guard status == noErr, let registeredHotKey else {
                print("Could not register the shortcut: \(status)")
                hotKey = nil
                return
            }

            hotKey = registeredHotKey
            self.onPress = onPress
            let installStatus = service.installHandler { [weak self] in
                self?.onPress?()
            }
            if installStatus != noErr {
                print("Could not install the shortcut handler: \(installStatus)")
                service.unregisterHotKey(registeredHotKey)
                hotKey = nil
                self.onPress = nil
            }
        }
    }
}
