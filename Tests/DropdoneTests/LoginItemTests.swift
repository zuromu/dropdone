import ServiceManagement
import XCTest

final class LoginItemTests: XCTestCase {
    private enum StubError: Error {
        case failed
    }

    func testIsEnabledOnlyWhenStatusIsEnabled() {
        let cases: [(SMAppService.Status, Bool)] = [
            (.enabled, true),
            (.notRegistered, false),
            (.requiresApproval, false),
            (.notFound, false)
        ]

        for (status, expected) in cases {
            let service = LoginItem.Service(
                status: { status },
                register: {},
                unregister: {},
                openSettings: {}
            )
            XCTAssertEqual(LoginItem.isEnabled(using: service), expected)
        }
    }

    func testTurningOffUnregistersWithoutOpeningSettings() {
        var status: SMAppService.Status = .enabled
        var registerCalls = 0
        var unregisterCalls = 0
        var openSettingsCalls = 0

        let service = LoginItem.Service(
            status: { status },
            register: { registerCalls += 1 },
            unregister: {
                unregisterCalls += 1
                status = .notRegistered
            },
            openSettings: { openSettingsCalls += 1 }
        )

        LoginItem.set(false, using: service)

        XCTAssertEqual(unregisterCalls, 1)
        XCTAssertEqual(registerCalls, 0)
        XCTAssertEqual(openSettingsCalls, 0)
        XCTAssertFalse(LoginItem.isEnabled(using: service))
    }

    func testTurningOffHandlesUnregisterErrorWithoutOpeningSettings() {
        var unregisterCalls = 0
        var openSettingsCalls = 0

        let service = LoginItem.Service(
            status: { .enabled },
            register: {},
            unregister: {
                unregisterCalls += 1
                throw StubError.failed
            },
            openSettings: { openSettingsCalls += 1 }
        )

        LoginItem.set(false, using: service)

        XCTAssertEqual(unregisterCalls, 1)
        XCTAssertEqual(openSettingsCalls, 0)
    }

    func testTurningOnRegistersAndStaysInAppWhenEnabled() {
        var status: SMAppService.Status = .notRegistered
        var registerCalls = 0
        var openSettingsCalls = 0

        let service = LoginItem.Service(
            status: { status },
            register: {
                registerCalls += 1
                status = .enabled
            },
            unregister: {},
            openSettings: { openSettingsCalls += 1 }
        )

        LoginItem.set(true, using: service)

        XCTAssertEqual(registerCalls, 1)
        XCTAssertEqual(openSettingsCalls, 0)
        XCTAssertTrue(LoginItem.isEnabled(using: service))
    }

    func testTurningOnOpensLoginItemsWhenRegistrationNeedsApproval() {
        var status: SMAppService.Status = .notRegistered
        var registerCalls = 0
        var openSettingsCalls = 0

        let service = LoginItem.Service(
            status: { status },
            register: {
                registerCalls += 1
                status = .requiresApproval
            },
            unregister: {},
            openSettings: { openSettingsCalls += 1 }
        )

        LoginItem.set(true, using: service)

        XCTAssertEqual(registerCalls, 1)
        XCTAssertEqual(openSettingsCalls, 1)
        XCTAssertFalse(LoginItem.isEnabled(using: service))
    }

    func testTurningOnOpensLoginItemsWhenRegisterThrowsAndNeedsApproval() {
        var status: SMAppService.Status = .notRegistered
        var registerCalls = 0
        var openSettingsCalls = 0

        let service = LoginItem.Service(
            status: { status },
            register: {
                registerCalls += 1
                status = .requiresApproval
                throw StubError.failed
            },
            unregister: {},
            openSettings: { openSettingsCalls += 1 }
        )

        LoginItem.set(true, using: service)

        XCTAssertEqual(registerCalls, 1)
        XCTAssertEqual(openSettingsCalls, 1)
        XCTAssertFalse(LoginItem.isEnabled(using: service))
    }

    func testTurningOnDoesNotOpenLoginItemsOnUnexpectedRegisterError() {
        var registerCalls = 0
        var openSettingsCalls = 0

        let service = LoginItem.Service(
            status: { .notRegistered },
            register: {
                registerCalls += 1
                throw StubError.failed
            },
            unregister: {},
            openSettings: { openSettingsCalls += 1 }
        )

        LoginItem.set(true, using: service)

        XCTAssertEqual(registerCalls, 1)
        XCTAssertEqual(openSettingsCalls, 0)
    }

    func testTurningOnWhenAlreadyWaitingForApprovalOpensLoginItemsDirectly() {
        var registerCalls = 0
        var openSettingsCalls = 0

        let service = LoginItem.Service(
            status: { .requiresApproval },
            register: { registerCalls += 1 },
            unregister: {},
            openSettings: { openSettingsCalls += 1 }
        )

        LoginItem.set(true, using: service)

        XCTAssertEqual(registerCalls, 0)
        XCTAssertEqual(openSettingsCalls, 1)
    }
}
