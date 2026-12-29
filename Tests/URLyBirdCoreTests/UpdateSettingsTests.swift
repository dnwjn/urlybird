import Foundation
import Testing
@testable import URLyBirdCore

/// The updater's privacy promises live in Info.plist; pin them.
@Suite struct UpdateSettingsTests {
    private func appInfo() throws -> [String: Any] {
        let plist = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Info.plist")
        let data = try Data(contentsOf: plist)
        return try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    @Test func noRequestsAndNoSilentInstallsByDefault() throws {
        let info = try appInfo()
        #expect(info["SUEnableAutomaticChecks"] as? Bool == false)
        #expect(info["SUAllowsAutomaticUpdates"] as? Bool == false)
        #expect(info["SUEnableSystemProfiling"] as? Bool == false)
        #expect(info["SUVerifyUpdateBeforeExtraction"] as? Bool == true)
    }

    @Test func updatesNeedARealPublicKey() {
        let key = Data(repeating: 7, count: 32).base64EncodedString()
        #expect(UpdateFeed.isConfigured(info: ["SUPublicEDKey": key]))
        #expect(!UpdateFeed.isConfigured(info: ["SUPublicEDKey": "SPARKLE_PUBLIC_KEY_MISSING"]))
        #expect(!UpdateFeed.isConfigured(info: ["SUPublicEDKey": ""]))
        #expect(!UpdateFeed.isConfigured(info: [:]))
    }
}
