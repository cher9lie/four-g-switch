import XCTest
import ModemCore

final class ReleaseCheckTests: XCTestCase {
    func testChannelsAndAssets() throws {
        let data = Data("""
        [
          {"tag_name":"v3.0.0-beta.10","draft":false,"prerelease":true,"assets":[{"name":"FourGSwitch-3.0.0-beta.10-macos-x86_64.dmg"}]},
          {"tag_name":"v9.0.0","draft":true,"prerelease":false,"assets":[{"name":"FourGSwitch-9.0.0-macos-x86_64.dmg"}]},
          {"tag_name":"v3.0.0-beta.8","draft":false,"prerelease":true,"assets":[{"name":"FourGSwitch-3.0.0-beta.8-macos-x86_64.dmg"}]}
        ]
        """.utf8)
        XCTAssertEqual(try ReleaseCheck.select(data, current: "3.0.0-beta.7", arch: "x86_64"), "v3.0.0-beta.10")
        XCTAssertNil(try ReleaseCheck.select(data, current: "3.0.0-beta.9", arch: "arm64"))
        XCTAssertNil(try ReleaseCheck.select(data, current: "2.0.0", arch: "x86_64"))
        XCTAssertFalse(ReleaseCheck.newer("v3.0.0/invalid", than: "1.0.0"))
        XCTAssertFalse(ReleaseCheck.newer("v3.0.0", than: "3.0.0"))
        XCTAssertTrue(ReleaseCheck.newer("v3.0.0", than: "3.0.0-beta.10"))
        XCTAssertThrowsError(try ReleaseCheck.select(Data(), current: "1.0.0", arch: "arm64"))
    }
}
