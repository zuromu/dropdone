import Carbon.HIToolbox
import XCTest

@MainActor
final class GlobalShortcutTests: XCTestCase {
    private final class Probe {}

    private let fakeRef1 = OpaquePointer(bitPattern: 0x1001)!
    private let fakeRef2 = OpaquePointer(bitPattern: 0x1002)!

    func testRegisterUsesControlOptionDAndInvokesCallbackOnPress() {
        var events: [String] = []
        var registeredKeyCode: UInt32?
        var registeredModifiers: UInt32?
        var registeredID: EventHotKeyID?
        var installedHandler: (@MainActor () -> Void)?

        let service = GlobalShortcut.Service(
            registerHotKey: { keyCode, modifiers, id in
                events.append("registerHotKey")
                registeredKeyCode = keyCode
                registeredModifiers = modifiers
                registeredID = id
                return (noErr, self.fakeRef1)
            },
            unregisterHotKey: { _ in
                events.append("unregisterHotKey")
            },
            installHandler: { handler in
                events.append("installHandler")
                installedHandler = handler
                return noErr
            }
        )

        let registrar = GlobalShortcut.Registrar(service: service)
        var presses = 0
        registrar.register {
            presses += 1
        }

        XCTAssertTrue(registrar.isRegistered)
        XCTAssertEqual(events, ["registerHotKey", "installHandler"])
        XCTAssertEqual(registeredKeyCode, UInt32(kVK_ANSI_D))
        XCTAssertEqual(registeredModifiers, UInt32(controlKey | optionKey))
        XCTAssertEqual(registeredID?.signature, OSType(0x4452_4F50))
        XCTAssertEqual(registeredID?.id, 1)

        installedHandler?()
        XCTAssertEqual(presses, 1)
    }

    func testRegisterWhenAlreadyRegisteredIsIgnored() {
        var registerCalls = 0
        var installCalls = 0
        var installedHandler: (@MainActor () -> Void)?

        let service = GlobalShortcut.Service(
            registerHotKey: { _, _, _ in
                registerCalls += 1
                return (noErr, self.fakeRef1)
            },
            unregisterHotKey: { _ in },
            installHandler: { handler in
                installCalls += 1
                installedHandler = handler
                return noErr
            }
        )

        let registrar = GlobalShortcut.Registrar(service: service)
        var firstPresses = 0
        var secondPresses = 0
        weak var weakProbe: Probe?

        registrar.register {
            firstPresses += 1
        }
        do {
            let probe = Probe()
            weakProbe = probe
            registrar.register {
                _ = probe
                secondPresses += 1
            }
        }

        XCTAssertEqual(registerCalls, 1)
        XCTAssertEqual(installCalls, 1)
        XCTAssertNil(weakProbe)

        installedHandler?()
        XCTAssertEqual(firstPresses, 1)
        XCTAssertEqual(secondPresses, 0)
    }

    func testHotKeyRegistrationFailureSkipsHandlerAndDoesNotRetainCallback() {
        var installCalls = 0
        var unregisterCalls = 0

        let service = GlobalShortcut.Service(
            registerHotKey: { _, _, _ in
                (OSStatus(eventHotKeyExistsErr), nil)
            },
            unregisterHotKey: { _ in
                unregisterCalls += 1
            },
            installHandler: { _ in
                installCalls += 1
                return noErr
            }
        )

        let registrar = GlobalShortcut.Registrar(service: service)
        weak var weakProbe: Probe?

        do {
            let probe = Probe()
            weakProbe = probe
            registrar.register {
                _ = probe
            }
        }

        XCTAssertFalse(registrar.isRegistered)
        XCTAssertEqual(installCalls, 0)
        XCTAssertEqual(unregisterCalls, 0)
        XCTAssertNil(weakProbe)
    }

    func testHotKeyRegistrationWithNilRefSkipsHandlerAndDoesNotRetainCallback() {
        var installCalls = 0
        var unregisterCalls = 0

        let service = GlobalShortcut.Service(
            registerHotKey: { _, _, _ in
                (noErr, nil)
            },
            unregisterHotKey: { _ in
                unregisterCalls += 1
            },
            installHandler: { _ in
                installCalls += 1
                return noErr
            }
        )

        let registrar = GlobalShortcut.Registrar(service: service)
        weak var weakProbe: Probe?

        do {
            let probe = Probe()
            weakProbe = probe
            registrar.register {
                _ = probe
            }
        }

        XCTAssertFalse(registrar.isRegistered)
        XCTAssertEqual(installCalls, 0)
        XCTAssertEqual(unregisterCalls, 0)
        XCTAssertNil(weakProbe)
    }

    func testHandlerInstallFailureUnregistersHotKeyAndReleasesCallback() {
        var unregisteredRefs: [EventHotKeyRef?] = []

        let service = GlobalShortcut.Service(
            registerHotKey: { _, _, _ in
                (noErr, self.fakeRef1)
            },
            unregisterHotKey: { ref in
                unregisteredRefs.append(ref)
            },
            installHandler: { _ in
                OSStatus(eventInternalErr)
            }
        )

        let registrar = GlobalShortcut.Registrar(service: service)
        weak var weakProbe: Probe?

        do {
            let probe = Probe()
            weakProbe = probe
            registrar.register {
                _ = probe
            }
        }

        XCTAssertFalse(registrar.isRegistered)
        XCTAssertEqual(unregisteredRefs.count, 1)
        XCTAssertEqual(unregisteredRefs.first ?? nil, fakeRef1)
        XCTAssertNil(weakProbe)
    }

    func testRegisterCanRetryAfterHotKeyRegistrationFailure() {
        var attempts = 0
        var installedHandler: (@MainActor () -> Void)?

        let service = GlobalShortcut.Service(
            registerHotKey: { _, _, _ in
                attempts += 1
                if attempts == 1 {
                    return (OSStatus(eventHotKeyExistsErr), nil)
                }
                return (noErr, self.fakeRef1)
            },
            unregisterHotKey: { _ in },
            installHandler: { handler in
                installedHandler = handler
                return noErr
            }
        )

        let registrar = GlobalShortcut.Registrar(service: service)
        var firstPresses = 0
        var secondPresses = 0

        registrar.register { firstPresses += 1 }
        XCTAssertFalse(registrar.isRegistered)

        registrar.register { secondPresses += 1 }
        XCTAssertTrue(registrar.isRegistered)

        installedHandler?()
        XCTAssertEqual(firstPresses, 0)
        XCTAssertEqual(secondPresses, 1)
    }

    func testRegisterCanRetryAfterHandlerInstallFailure() {
        var registerAttempts = 0
        var installAttempts = 0
        var unregisteredRefs: [EventHotKeyRef?] = []
        var installedHandler: (@MainActor () -> Void)?

        let service = GlobalShortcut.Service(
            registerHotKey: { _, _, _ in
                registerAttempts += 1
                return (noErr, registerAttempts == 1 ? self.fakeRef1 : self.fakeRef2)
            },
            unregisterHotKey: { ref in
                unregisteredRefs.append(ref)
            },
            installHandler: { handler in
                installAttempts += 1
                if installAttempts == 1 {
                    return OSStatus(eventInternalErr)
                }
                installedHandler = handler
                return noErr
            }
        )

        let registrar = GlobalShortcut.Registrar(service: service)
        var firstPresses = 0
        var secondPresses = 0

        registrar.register { firstPresses += 1 }
        XCTAssertFalse(registrar.isRegistered)
        XCTAssertEqual(unregisteredRefs.count, 1)
        XCTAssertEqual(unregisteredRefs.first ?? nil, fakeRef1)

        registrar.register { secondPresses += 1 }
        XCTAssertTrue(registrar.isRegistered)

        installedHandler?()
        XCTAssertEqual(firstPresses, 0)
        XCTAssertEqual(secondPresses, 1)
    }
}
