import AppKit

@MainActor
final class ExtensionMenuBarHost: ExtensionHostContext {
    let owner: InstalledExtension
    let storage: ExtensionStorage
    private let reference: ExtensionCommandRef
    private var isInteractive: Bool
    /// A menu refresh tick stays silent; a background `no-view` launch has only its HUD to speak.
    private let speaksInBackground: Bool
    private weak var manager: ExtensionManager?
    private weak var coordinator: ExtensionCoordinator?

    init(
        owner: InstalledExtension, command: ExtensionCommand, launchType: ExtensionLaunchType,
        storage: ExtensionStorage,
        manager: ExtensionManager, coordinator: ExtensionCoordinator
    ) {
        self.owner = owner
        reference = ExtensionCommandRef(extensionName: owner.manifest.name, commandName: command.name)
        isInteractive = launchType == .userInitiated
        speaksInBackground = command.mode == .noView
        self.storage = storage
        self.manager = manager
        self.coordinator = coordinator
    }

    var activeExtensionName: String? { owner.manifest.name }
    var activeLaunchType: ExtensionLaunchType { isInteractive ? .userInitiated : .background }
    var isOpenedByUser: Bool { isInteractive }
    /// True only while an item's action is in flight, never during the menu's own render.
    var isRunningAction = false
    var isActingForUser: Bool { isRunningAction }
    var targetApp: NSRunningApplication? { NSWorkspace.shared.frontmostApplication }
    var applicationURLs: [URL] { coordinator?.applicationURLs ?? [] }

    func enableInteraction() { isInteractive = true }
    func dismissForPaste() -> InjectionTarget? { InjectionTarget.current() }
    func closeMainWindow(clearRootSearch: Bool) {}
    func reopenPalette() { coordinator?.reopenPalette(hasRunningCommand: false) }
    func popToRoot() {}
    func clearSearchBar() {}
    func openPreferences(scope: String) { coordinator?.showExtensionSettings(for: owner) }
    func updateCommandMetadata(subtitle: String?) {
        manager?.updateCommandMetadata(subtitle: subtitle, for: reference)
    }
    func present(toast: ExtensionToast) -> Int { 0 }
    func update(toast id: Int, with toast: ExtensionToast) {}
    func hide(toast id: Int) {}

    func showHUD(_ text: String) {
        if isInteractive || speaksInBackground { coordinator?.showHUD(text) }
    }

    func confirmAlert(_ alert: ExtensionAlert) async -> Bool {
        guard isInteractive else { return false }
        return await coordinator?.confirmExtensionAlert(alert) ?? false
    }

    func openWithPicker(path: String) async { await manager?.openWithPicker(path: path) }

    func launch(
        command: String, extensionName: String?, arguments: [String: String],
        fallbackText: String?, launchType: ExtensionLaunchType, launchContext: [String: RenderValue],
        openedByUser: Bool
    ) throws {
        try manager?.launch(
            command: command, extensionName: extensionName ?? owner.manifest.name,
            arguments: arguments, fallbackText: fallbackText, launchType: launchType,
            launchContext: launchContext, openedByUser: openedByUser)
    }

    func launch(_ link: ExtensionDeepLink, openedByUser: Bool) throws {
        try manager?.launch(link, openedByUser: openedByUser)
    }

    func createQuicklink(
        name: String, link: String, application: RenderValue?, icon: RenderValue?
    ) throws {
        guard isInteractive, let coordinator else {
            throw ExtensionHostError.unsupported("CreateQuicklink from a menu-bar command")
        }
        try coordinator.createExtensionQuicklink(
            name: name, link: link, application: application, icon: icon)
    }

    func toggleQuickLook(path: String, title: String?) {
        guard isInteractive else { return }
        coordinator?.toggleExtensionQuickLook(path: path, title: title)
    }
}
