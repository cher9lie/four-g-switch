import Foundation
import ModemCore
import XCTest

final class USBReconnectTests: XCTestCase {
    // Manual hardware test only. This changes modem settings and can use mobile data.
    // Start with one Windows-ready module and quit other USB clients first.
    func testMacThenWindowsAcrossReenumeration() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FOURG_USB_ROUNDTRIP"] == "1")
        let coordinator = DeviceCoordinator(controller: ModemController())
        let initial = await coordinator.refresh()
        try XCTSkipUnless(initial.preparedForWindows, "Requires a Windows-ready module")
        let apple = try await coordinator.setMode(.apple)
        XCTAssertTrue(apple.connected, apple.accessibilityValue)
        let windows = try await coordinator.setMode(.windows)
        XCTAssertTrue(windows.preparedForWindows, windows.accessibilityValue)
        let refreshed = await coordinator.refresh()
        XCTAssertTrue(refreshed.preparedForWindows, refreshed.accessibilityValue)
    }
}
