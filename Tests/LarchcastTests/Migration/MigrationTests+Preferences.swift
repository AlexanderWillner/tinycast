import Foundation
import Testing

@testable import Larchcast

extension MigrationTests {
    @Test func tinycastPreferencesPlistMigratesEverySettingWithoutSettingsJSON() async throws {
        let scratch = try ScratchDirectory("preferences")
        let home = scratch.url.appending(path: "home", directoryHint: .isDirectory)
        let support = LegacyDataLocations.tinycastSupportDirectories(home: home)[0]
        let prefs = LegacyDataLocations.preferencesPlist(
            bundleID: LegacyDataLocations.tinycastBundleIDs[0], home: home)
        try createDirectory(support)
        try createDirectory(prefs.deletingLastPathComponent())

        let layout = WindowLayout(
            name: "Work",
            entries: [
                WindowLayoutEntry(
                    bundleID: "com.apple.Safari",
                    display: WindowLayoutDisplay(uuid: "D-1", name: "Display"))
            ])
        let room = Room(
            name: "Office",
            windows: [
                RoomWindow(bundleID: "com.apple.Safari", appName: "Safari", title: "Home")
            ])
        let size = CustomWindowSize(name: "Half")
        let connection = AIConnection(name: "Local")
        let mcpServer = MCPServer(
            name: "Local", slug: "local",
            transport: .stdio(command: "echo", arguments: [], environmentKeys: []))
        let weather = WeatherPlace(
            city: "Berlin", latitude: 52.52, longitude: 13.405, zone: "Europe/Berlin")
        let customCommand = CustomCommand(name: "Run", command: "echo hi")
        let encoder = JSONEncoder()

        let plist: [String: Any] = [
            "showInMenuBar": false,
            "appearance": "dark",
            "interfaceSize": "large",
            "compactMode": true,
            "clipboardRetentionDays": 30,
            "numberShortcutsOpenItems": true,
            "AppleLanguages": ["de"],
            "launcherSearchScopes": ["/Applications", "/opt"],
            "widgetLayout": try encoder.encode(WidgetLayout()),
            "aiWebSearch": true,
            "aiSystemPrompt": "Be brief",
            "aiRetentionDays": 30,
            "aiOpensTo": 1,
            "aiNewChatAfterMinutes": 10,
            "aiToolRounds": 50,
            "dictationMode": "pushToTalk",
            "dictationModel": "ultra",
            "dictationIdleReleaseMinutes": 5,
            "dictationLanguage": "de-DE",
            "quickActionLanguage": "de",
            "autoSwitchInputSource": "com.apple.keylayout.ABC",
            "meetingBrowser": "com.apple.Safari",
            "widgetFlight": "LH123",
            "aiEnabled": true,
            "mcpEnabled": true,
            "clipboardTextSearchEnabled": true,
            "aiConnections": try encoder.encode([connection]),
            "aiDefaultModel": try encoder.encode(AIModelSelection.appleIntelligence),
            "aiInstalledProviders": try encoder.encode([InstalledAIKind.codex]),
            "aiShownModels": ["openai": ["gpt-4"]],
            "aiDisabledRoutes": ["claude"],
            "aiInstalledOverrides": try encoder.encode([
                "codex": InstalledAIOverride(commandPath: "/usr/bin/codex", environmentNames: ["KEY"])
            ]),
            "mcpServers": try encoder.encode([mcpServer]),
            "quickActionModel": try encoder.encode(AIModelSelection.appleIntelligence),
            "quickActionModelOverrides": try encoder.encode(
                ["fix": AIModelSelection.appleIntelligence]),
            "quickActionPreviews": ["fix": true],
            "quickActionInstructions": ["fix": "Be short"],
            "extensionPackageManager": "automatic",
            "extensionCustomSearchPaths": ["/opt/bin"],
            "weatherPlace": try encoder.encode(weather),
            "palettePosition": ["D-1": [1.0, 2.0]],
            "paletteExpandedCenterDisplays": ["D-1"],
            "windowLayouts": try encoder.encode([layout]),
            "windowRooms": try encoder.encode([room]),
            "customWindowSizes": try encoder.encode([size]),
            "customCommands": try encoder.encode([customCommand]),
            "allowedDeepLinks": ["larchcast://run"],
        ]
        try writePlist(plist, to: prefs)
        let source = MigrationSource(
            kind: .tinycast, label: "Tinycast", url: prefs, files: [prefs], directories: [support])
        let outcome = await MigrationPlanBuilder.build(
            sources: [source], passphrase: nil,
            workspace: scratch.url.appending(path: "w", directoryHint: .isDirectory),
            spelling: HotKeySpelling(characters: [:], hyperModifiers: nil))
        guard case .plan(let plan) = outcome else { Issue.record("expected plan"); return }
        let payload = plan.payload

        #expect(payload.settings?.showInMenuBar == false)
        #expect(payload.settings?.appearance == "dark")
        #expect(payload.settings?.interfaceSize == "large")
        #expect(payload.settings?.compactMode == true)
        #expect(payload.settings?.clipboardRetentionDays == 30)
        #expect(payload.settings?.numberShortcutsOpenItems == true)
        #expect(payload.settings?.language == "de")
        #expect(payload.settings?.searchScopes == ["/Applications", "/opt"])
        #expect(payload.settings?.widgetLayout != nil)

        let extras: [AppSettingsKey: SettingsStoredValue] = try #require(payload.extraDefaults)
        #expect(extras[.aiWebSearch] == .bool(true))
        #expect(extras[.aiSystemPrompt] == .string("Be brief"))
        #expect(extras[.aiRetention] == .int(30))
        #expect(extras[.aiOpensTo] == .int(1))
        #expect(extras[.aiNewChatAfter] == .int(10))
        #expect(extras[.aiToolRounds] == .int(50))
        #expect(extras[.dictationMode] == .string("pushToTalk"))
        #expect(extras[.dictationIdleRelease] == .int(5))
        #expect(extras[.meetingBrowser] == .string("com.apple.Safari"))
        #expect(extras[.autoSwitchInputSource] == .string("com.apple.keylayout.ABC"))
        #expect(extras[.widgetFlight] == .string("LH123"))
        #expect(extras[.quickActionLanguage] == .string("de"))
        guard case .data(let mcpData)? = extras[.mcpServers] else {
            Issue.record("missing MCP server data")
            return
        }
        #expect(try JSONDecoder().decode([MCPServer].self, from: mcpData) == [mcpServer])
        #expect(extras[.quickActionPreviews] == .dictionary(["fix": .bool(true)]))
        #expect(
            extras[.palettePosition]
                == .dictionary(["D-1": .array([.double(1.0), .double(2.0)])]))
        guard case .data(let weatherData)? = extras[.weatherPlace] else {
            Issue.record("missing weather place data")
            return
        }
        #expect(try JSONDecoder().decode(WeatherPlace.self, from: weatherData) == weather)

        #expect(payload.windowLayouts?.map(\.name) == ["Work"])
        #expect(payload.windowRooms?.map(\.name) == ["Office"])
        #expect(payload.customWindowSizes?.map(\.name) == ["Half"])
        #expect(payload.customCommands?.map(\.name) == ["Run"])
        #expect(payload.capabilitySwitches == [.ai, .mcp, .clipboardTextSearch])
        #expect(payload.keychainItems.contains(MigrationKeychainHints.all[0]))
        #expect(payload.keychainItems.contains(MigrationKeychainHints.all[1]))
        #expect(payload.keychainItems.contains(MigrationKeychainHints.all[2]))
        #expect(payload.keychainItems.contains(MigrationKeychainHints.all[3]))
        #expect(payload.skipped.contains { $0.contains("deep links") })
        #expect(payload.previewCounts.windowLayouts == 1)
        #expect(payload.previewCounts.windowRooms == 1)
        #expect(payload.previewCounts.customWindowSizes == 1)
        #expect(plan.danger.capabilitySwitches == [.ai, .mcp, .clipboardTextSearch])
        #expect(plan.danger.executableCommands == 1)
    }

    @Test func settingsJSONAndPlistFillEachOtherWithoutConflicts() async throws {
        let scratch = try ScratchDirectory("preferences-merge")
        let home = scratch.url.appending(path: "home", directoryHint: .isDirectory)
        let support = LegacyDataLocations.tinycastSupportDirectories(home: home)[0]
        let config = home.appending(path: ".config/tinycast/settings.json")
        let prefs = LegacyDataLocations.preferencesPlist(
            bundleID: LegacyDataLocations.tinycastBundleIDs[0], home: home)
        try createDirectory(support)
        try createDirectory(prefs.deletingLastPathComponent())
        try writeJSON(["general": ["showInMenuBar": false], "dictation": ["mode": "toggle"]], to: config)
        try writePlist(
            [
                "showInMenuBar": true,
                "appearance": "dark",
                "aiWebSearch": true,
                "dictationMode": "pushToTalk",
            ], to: prefs)
        let source = MigrationSource(
            kind: .tinycast, label: "Tinycast", url: config, files: [config, prefs],
            directories: [support])
        let outcome = await MigrationPlanBuilder.build(
            sources: [source], passphrase: nil,
            workspace: scratch.url.appending(path: "w", directoryHint: .isDirectory),
            spelling: HotKeySpelling(characters: [:], hyperModifiers: nil))
        guard case .plan(let plan) = outcome else { Issue.record("expected plan"); return }
        let payload = plan.payload
        #expect(payload.settings?.showInMenuBar == false)
        #expect(payload.settings?.appearance == "dark")
        #expect(payload.extraDefaults?[.dictationMode] == .string("toggle"))
        #expect(payload.extraDefaults?[.aiWebSearch] == .bool(true))
        #expect(plan.conflicts.isEmpty)
    }

    @Test func extraDefaultsKeepMCPBehindTheConfirmation() {
        var payload = MigrationPayload()
        payload.extraDefaults = [
            .mcpServers: .data(Data("[]".utf8)),
            .aiWebSearch: .bool(true),
        ]
        payload.capabilitySwitches = [.ai, .mcp, .clipboardTextSearch]

        let safeExtras: [AppSettingsKey: SettingsStoredValue] = [.aiWebSearch: .bool(true)]
        #expect(
            MigrationApplier.extrasForApplication(payload, allowDangerous: false) == safeExtras)
        #expect(
            MigrationApplier.extrasForApplication(payload, allowDangerous: true)?.count == 2)
        #expect(MigrationApplier.capabilitiesForApplication(payload, allowDangerous: false).isEmpty)
        let allowed: Set<MigrationCapability> = [.ai, .mcp, .clipboardTextSearch]
        #expect(
            MigrationApplier.capabilitiesForApplication(payload, allowDangerous: true) == allowed)
    }
}

private func bridged(_ value: Any) -> Any {
    if let dictionary = value as? [String: Any] {
        let result = NSMutableDictionary()
        for (key, item) in dictionary { result[key] = bridged(item) }
        return result
    }
    if let array = value as? [Any] {
        let result = NSMutableArray()
        for item in array { result.add(bridged(item)) }
        return result
    }
    return value
}

private func writePlist(_ object: [String: Any], to url: URL) throws {
    let data = try PropertyListSerialization.data(
        fromPropertyList: bridged(object), format: .binary, options: 0)
    try writeData(data, to: url)
}

private func writeData(_ data: Data, to url: URL) throws {
    try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url, options: .atomic)
}

private func writeJSON(_ object: Any, to url: URL) throws {
    try writeData(
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), to: url)
}

private func createDirectory(_ url: URL) throws {
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
}
