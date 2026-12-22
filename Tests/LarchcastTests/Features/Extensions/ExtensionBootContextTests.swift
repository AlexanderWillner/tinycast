import Foundation
import Testing

@testable import Larchcast

struct ExtensionBootContextTests {
    private static func environment(
        commandMode: ExtensionCommandMode = .view, isDarkAppearance: Bool = true
    ) throws -> [String: Any] {
        let context = ExtensionLaunchContext(
            extensionName: "color-picker",
            ownerOrAuthorName: "thomas",
            commandName: "pick-color",
            commandMode: commandMode,
            assetsPath: "/tmp/assets",
            supportPath: "/tmp/support",
            preferences: [:],
            caches: [:],
            arguments: ["ignored": "value"],
            isDarkAppearance: isDarkAppearance,
            launchContext: ["source": .string("menu-bar")],
            canAccessAI: true)
        let data = Data(context.jsonString().utf8)
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(root["environment"] as? [String: Any])
    }

    @Test func launchContextExposesEntryPointStoreHandleAndTheme() throws {
        let environment = try Self.environment()
        #expect(environment["ownerOrAuthorName"] as? String == "thomas")
        #expect(environment["entryPointName"] as? String == "pick-color")
        #expect(environment["entryPointMode"] as? String == "view")
        #expect(environment["entryPointType"] as? String == "command")
        #expect(environment["theme"] as? String == "dark")
        #expect(environment["appearance"] as? String == "dark")
        let launchContext = try #require(environment["launchContext"] as? [String: Any])
        #expect(launchContext["source"] as? String == "menu-bar")
    }

    @Test func menuBarContextKeepsItsModeAndLightTheme() throws {
        let environment = try Self.environment(commandMode: .menuBar, isDarkAppearance: false)
        #expect(environment["entryPointMode"] as? String == "menu-bar")
        #expect(environment["commandMode"] as? String == "menu-bar")
        #expect(environment["theme"] as? String == "light")
    }
}
