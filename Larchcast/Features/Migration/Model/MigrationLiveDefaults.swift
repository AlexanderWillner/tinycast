import Foundation

/// Reads Tinycast and Pipcast's UserDefaults plist, the source of every preference when their
/// optional settings.json mirror stayed off, into the same typed values that file produces.
enum MigrationLiveDefaults {
    enum ExtraKind {
        case bool
        case string
        case int
    }

    struct ExtraField {
        let fileKey: SettingsFileKey
        let appKey: AppSettingsKey
        let kind: ExtraKind
    }

    /// Settings the typed settings.json fields carry, keyed by the UserDefaults name behind them.
    static let fieldKeys: [SettingsFileKey: AppSettingsKey] = [
        .clipboardEnabled: .clipboardEnabled,
        .clipboardRetention: .clipboardRetention,
        .clipboardDefaultAction: .clipboardDefaultAction,
        .clipboardDisabledApps: .clipboardDisabledApps,
        .hyperKey: .hyperKey,
        .hyperKeyIncludesShift: .hyperKeyIncludesShift,
        .hyperKeyQuickPress: .hyperKeyQuickPress,
        .hyperKeySecureInputCompatibility: .hyperKeySecureInputCompatibility,
        .emojiEnabled: .emojiEnabled,
        .emojiSkinTone: .emojiSkinTone,
        .emojiGridColumns: .emojiGridColumns,
        .showInMenuBar: .showInMenuBar,
        .automaticallyCheckForUpdates: .automaticallyCheckForUpdates,
        .popToRootTimeout: .popToRootTimeout,
        .escapeKeyBehavior: .escapeKeyBehavior,
        .numberShortcutsOpenItems: .numberShortcutsOpenItems,
        .appearance: .appearance,
        .language: .language,
        .calcNumberStyle: .calcNumberStyle,
        .interfaceSize: .interfaceSize,
        .compactMode: .compactMode,
        .widgetLayout: .widgetLayout,
        .compactBarCommands: .compactBarCommands,
        .searchScopes: .searchScopes,
        .launcherShowsSuggestions: .launcherShowsSuggestions,
        .rootSearchSensitivity: .rootSearchSensitivity,
        .openOnCursorScreen: .openOnCursorScreen,
        .paletteDraggable: .paletteDraggable,
        .animationsEnabled: .animationsEnabled,
        .iconStyle: .iconStyle,
        .fileSearchEnabled: .fileSearchEnabled,
        .fileSearchScopes: .fileSearchScopes,
        .fileSearchIgnorePatterns: .fileSearchIgnorePatterns,
        .fileSearchRemovedDefaultPatterns: .fileSearchRemovedDefaultPatterns,
        .fileSearchShowInLauncher: .fileSearchShowInLauncher,
        .fileSearchIncludesHiddenFiles: .fileSearchIncludesHiddenFiles,
        .notesEnabled: .notesEnabled,
        .notesRendersMarkdown: .notesRendersMarkdown,
        .notesShowsFormattingBar: .notesShowsFormattingBar,
        .notesShowsInMenuBar: .notesShowsInMenuBar,
        .notesFolder: .notesFolder,
        .customCommandsEnabled: .customCommandsEnabled,
        .customCommandsShowInLauncher: .customCommandsShowInLauncher,
        .snippetsShowInLauncher: .snippetsShowInLauncher,
        .snippetsFolder: .snippetsFolder,
        .snippetDefaultAction: .snippetDefaultAction,
        .navigationEnabled: .navigationEnabled,
        .menuSearchDisabledApps: .menuSearchDisabledApps,
        .menuSearchShowsAppleMenu: .menuSearchShowsAppleMenu,
        .windowManagementEnabled: .windowManagementEnabled,
        .windowManagementShowInLauncher: .windowManagementShowInLauncher,
        .windowGap: .windowGap,
        .windowCycle: .windowCycle,
        .windowWrapsDisplays: .windowWrapsDisplays,
        .windowKeepsProportions: .windowKeepsProportions,
        .windowLayoutsShowInLauncher: .windowLayoutsShowInLauncher,
        .windowRoomsShowInLauncher: .windowRoomsShowInLauncher,
        .quicklinksEnabled: .quicklinksEnabled,
        .quicklinksShowInLauncher: .quicklinksShowInLauncher,
        .quicklinkOpensNewWindow: .quicklinkOpensNewWindow,
        .quicklinkPassesSelectedText: .quicklinkPassesSelectedText,
        .quicklinkConfirmsBeforeDelete: .quicklinkConfirmsBeforeDelete,
        .appleShortcutsEnabled: .appleShortcutsEnabled,
        .extensionsShowInLauncher: .extensionsShowInLauncher,
        .calendarShowInLauncher: .calendarShowInLauncher,
        .calendarLauncherLimit: .calendarLauncherLimit,
        .calendarSpan: .calendarSpan,
        .joinWindowMinutes: .joinWindowMinutes,
        .autoJoinConfirms: .autoJoinConfirms,
        .autoJoinNamedProvidersOnly: .autoJoinNamedProvidersOnly,
        .menuBarEvents: .menuBarEvents,
        .calendarMenuBarDisplay: .calendarMenuBarDisplay,
        .menuBarLinkedEventsOnly: .menuBarLinkedEventsOnly,
        .calendarMenuBarHidesWhenEmpty: .calendarMenuBarHidesWhenEmpty,
        .hideCurrentEvent: .hideCurrentEvent,
        .supportReminders: .supportReminders,
    ]

    /// Preferences that never ride a backup but are safe to adopt on the same Mac.
    static let extraFields: [ExtraField] = [
        ExtraField(fileKey: .autoSwitchInputSource, appKey: .autoSwitchInputSource, kind: .string),
        ExtraField(fileKey: .widgetFlight, appKey: .widgetFlight, kind: .string),
        ExtraField(fileKey: .meetingBrowser, appKey: .meetingBrowser, kind: .string),
        ExtraField(fileKey: .aiWebSearch, appKey: .aiWebSearch, kind: .bool),
        ExtraField(fileKey: .aiChoices, appKey: .aiChoices, kind: .bool),
        ExtraField(fileKey: .aiExpandsReasoning, appKey: .aiExpandsReasoning, kind: .bool),
        ExtraField(fileKey: .aiUsageMenuBar, appKey: .aiUsageMenuBar, kind: .bool),
        ExtraField(fileKey: .aiUsageAlerts, appKey: .aiUsageAlerts, kind: .bool),
        ExtraField(fileKey: .aiSystemPrompt, appKey: .aiSystemPrompt, kind: .string),
        ExtraField(fileKey: .aiSystemPromptEnabled, appKey: .aiSystemPromptEnabled, kind: .bool),
        ExtraField(fileKey: .aiRetention, appKey: .aiRetention, kind: .int),
        ExtraField(fileKey: .aiOpensTo, appKey: .aiOpensTo, kind: .int),
        ExtraField(fileKey: .aiNewChatAfter, appKey: .aiNewChatAfter, kind: .int),
        ExtraField(fileKey: .aiToolRounds, appKey: .aiToolRounds, kind: .int),
        ExtraField(fileKey: .quickActionLanguage, appKey: .quickActionLanguage, kind: .string),
        ExtraField(fileKey: .dictationMode, appKey: .dictationMode, kind: .string),
        ExtraField(fileKey: .dictationModel, appKey: .dictationModel, kind: .string),
        ExtraField(fileKey: .dictationMicrophone, appKey: .dictationMicrophone, kind: .string),
        ExtraField(fileKey: .dictationDestination, appKey: .dictationDestination, kind: .string),
        ExtraField(
            fileKey: .dictationAdaptsCapitalization, appKey: .dictationAdaptsCapitalization,
            kind: .bool),
        ExtraField(fileKey: .dictationLiveInsertion, appKey: .dictationLiveInsertion, kind: .bool),
        ExtraField(fileKey: .dictationPlaysSounds, appKey: .dictationPlaysSounds, kind: .bool),
        ExtraField(fileKey: .dictationIdleRelease, appKey: .dictationIdleRelease, kind: .int),
        ExtraField(fileKey: .dictationLanguage, appKey: .dictationLanguage, kind: .string),
    ]

    /// Switches that need the migration's single confirmation before they turn on.
    static let capabilityKeys: [(AppSettingsKey, MigrationCapability)] = [
        (.snippetsEnabled, .snippets),
        (.extensionsEnabled, .extensions),
        (.calendarEnabled, .calendar),
        (.cameraPreview, .cameraPreview),
        (.quickActionsEnabled, .quickActions),
        (.customCommandsEnabled, .customCommands),
        (.dictationEnabled, .dictation),
        (.autoJoinMeetings, .autoJoinMeetings),
        (.aiEnabled, .ai),
        (.mcpEnabled, .mcp),
        (.clipboardTextSearchEnabled, .clipboardTextSearch),
    ]

    static func values(from plist: [String: Any]) -> [SettingsFileKey: SettingsFileJSON] {
        var values: [SettingsFileKey: SettingsFileJSON] = [:]
        for (fileKey, appKey) in fieldKeys {
            guard let raw = plist[appKey.rawValue],
                let json = jsonValue(for: fileKey, raw: raw)
            else { continue }
            values[fileKey] = json
        }
        for field in extraFields {
            guard let raw = plist[field.appKey.rawValue],
                let json = jsonValue(for: field.fileKey, raw: raw)
            else { continue }
            values[field.fileKey] = json
        }
        return values
    }

    static func extras(from plist: [String: Any]) -> [AppSettingsKey: SettingsStoredValue] {
        var extras: [AppSettingsKey: SettingsStoredValue] = [:]

        func string(_ key: AppSettingsKey) {
            guard let value = plist[key.rawValue] as? String else { return }
            extras[key] = .string(value)
        }
        func strings(_ key: AppSettingsKey) {
            guard let value = plist[key.rawValue] as? [String] else { return }
            extras[key] = .array(value.map { .string($0) })
        }
        func dictionary(_ key: AppSettingsKey) {
            guard let raw = plist[key.rawValue], let value = SettingsStoredValue(raw),
                case .dictionary = value
            else { return }
            extras[key] = value
        }
        func data<Value: Decodable>(_ key: AppSettingsKey, as type: Value.Type, valid: (Value) -> Bool = { _ in true }) {
            guard let raw = plist[key.rawValue] as? Data,
                let value = try? JSONDecoder().decode(Value.self, from: raw), valid(value)
            else { return }
            extras[key] = .data(raw)
        }

        string(.extensionPackageManager)
        strings(.extensionCustomSearchPaths)
        data(.weatherPlace, as: WeatherPlace.self) { $0.isValid }
        dictionary(.palettePosition)
        strings(.paletteExpandedCenterDisplays)
        data(.aiInstalledProviders, as: [InstalledAIKind].self)
        data(.aiConnections, as: [AIConnection].self)
        data(.aiDefaultModel, as: AIModelSelection.self)
        dictionary(.aiShownModels)
        strings(.aiDisabledRoutes)
        data(.aiInstalledOverrides, as: [String: InstalledAIOverride].self)
        data(.mcpServers, as: [MCPServer].self)
        data(.quickActionModel, as: AIModelSelection.self)
        data(.quickActionModelOverrides, as: [String: AIModelSelection].self)
        dictionary(.quickActionPreviews)
        dictionary(.quickActionInstructions)
        return extras
    }

    static func capabilities(from plist: [String: Any]) -> Set<MigrationCapability> {
        var result = Set<MigrationCapability>()
        for (key, capability) in capabilityKeys where bool(plist[key.rawValue]) == true {
            result.insert(capability)
        }
        return result
    }

    static func windows(from plist: [String: Any]) -> (
        layouts: [WindowLayout]?, rooms: [Room]?, sizes: [CustomWindowSize]?, skipped: [String]
    ) {
        var skipped: [String] = []
        func decode<Value: Decodable>(_ type: Value.Type, key: String) -> Value? {
            guard let raw = plist[key] else { return nil }
            guard let data = raw as? Data, let value = try? JSONDecoder().decode(type, from: data)
            else {
                skipped.append(
                    String(
                        localized: "Skipped window layouts, rooms or sizes that couldn't be read."))
                return nil
            }
            return value
        }
        let layouts = decode([WindowLayout].self, key: "windowLayouts")
        let rooms = decode([Room].self, key: "windowRooms")
        let sizes = decode([CustomWindowSize].self, key: "customWindowSizes")
        return (layouts, rooms, sizes, skipped)
    }

    static func keychainItems(from plist: [String: Any]) -> [String] {
        var hints: [String] = []
        let hasAI =
            bool(plist[AppSettingsKey.aiEnabled.rawValue]) == true
            || !isEmptyData(plist[AppSettingsKey.aiConnections.rawValue])
            || !isEmptyData(plist[AppSettingsKey.aiInstalledProviders.rawValue])
        if hasAI {
            hints.append(MigrationKeychainHints.all[0])
            hints.append(MigrationKeychainHints.all[1])
        }
        if bool(plist[AppSettingsKey.mcpEnabled.rawValue]) == true
            || !isEmptyData(plist[AppSettingsKey.mcpServers.rawValue])
        {
            hints.append(MigrationKeychainHints.all[2])
        }
        if !isEmptyData(plist[AppSettingsKey.aiInstalledOverrides.rawValue])
            || !isEmptyData(plist[AppSettingsKey.aiInstalledProviders.rawValue])
        {
            hints.append(MigrationKeychainHints.all[3])
        }
        return hints
    }

    static func customCommands(from plist: [String: Any]) -> [CustomCommand]? {
        guard let data = plist["customCommands"] as? Data,
            let commands = try? JSONDecoder().decode([CustomCommand].self, from: data),
            !commands.isEmpty
        else { return nil }
        return commands
    }

    static func skippedExclusions(from plist: [String: Any]) -> [String] {
        var skipped: [String] = []
        if let links = plist[AppSettingsKey.allowedDeepLinks.rawValue] as? [String],
            !links.isEmpty
        {
            skipped.append(String(localized: "Skipped deep links that run commands."))
        }
        return skipped
    }

    // MARK: - Conversion

    private static func jsonValue(for key: SettingsFileKey, raw: Any) -> SettingsFileJSON? {
        switch key {
        case .language:
            if let strings = raw as? [String], let first = strings.first {
                return .string(first)
            }
            if let string = raw as? String { return .string(string) }
            return nil
        case .widgetLayout:
            guard let data = raw as? Data,
                let layout = try? JSONDecoder().decode(WidgetLayout.self, from: data),
                WidgetLayout.valid(layout)
            else { return nil }
            return layout.settingsJSON
        default:
            return plainValue(raw)
        }
    }

    private static func plainValue(_ raw: Any) -> SettingsFileJSON? {
        if let number = raw as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return .bool(number.boolValue)
            }
            if CFNumberIsFloatType(number) {
                return .number(number.doubleValue)
            }
            return .number(Double(number.intValue))
        }
        if let string = raw as? String { return .string(string) }
        if let items = raw as? [Any] {
            var strings: [SettingsFileJSON] = []
            for item in items {
                guard let string = item as? String else { return nil }
                strings.append(.string(string))
            }
            return .array(strings)
        }
        return nil
    }

    private static func bool(_ raw: Any?) -> Bool? {
        guard let raw else { return nil }
        if let number = raw as? NSNumber {
            guard CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
            return number.boolValue
        }
        return raw as? Bool
    }

    private static func isEmptyData(_ raw: Any?) -> Bool {
        guard let data = raw as? Data else { return true }
        if data.isEmpty { return true }
        if let array = try? JSONSerialization.jsonObject(with: data) as? [Any] {
            return array.isEmpty
        }
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return object.isEmpty
        }
        return false
    }
}
