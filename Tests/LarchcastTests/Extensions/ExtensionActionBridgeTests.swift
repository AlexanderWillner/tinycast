import AppKit
import Foundation
import Testing

@testable import Larchcast

@MainActor
private final class ExtensionActionContextSpy: ExtensionHostContext {
    let storage: ExtensionStorage
    var activeExtensionName: String? { "fixture" }
    var activeLaunchType: ExtensionLaunchType = .userInitiated
    var isOpenedByUser = true
    var targetApp: NSRunningApplication? { nil }
    var applicationURLs: [URL] { [] }
    var createdQuicklink: (name: String, link: String, application: RenderValue?, icon: RenderValue?)?
    var toggledQuickLook: (path: String, title: String?)?

    init(storage: ExtensionStorage) {
        self.storage = storage
    }

    func dismissForPaste() -> InjectionTarget? { nil }
    func closeMainWindow(clearRootSearch: Bool) {}
    func reopenPalette() {}
    func popToRoot() {}
    func clearSearchBar() {}
    func openPreferences(scope: String) {}
    func updateCommandMetadata(subtitle: String?) {}
    func present(toast: ExtensionToast) -> Int { 0 }
    func update(toast id: Int, with toast: ExtensionToast) {}
    func hide(toast id: Int) {}
    func showHUD(_ text: String) {}
    func confirmAlert(_ alert: ExtensionAlert) async -> Bool { false }
    func openWithPicker(path: String) async {}

    func launch(
        command: String, extensionName: String?, arguments: [String: String],
        fallbackText: String?, launchType: ExtensionLaunchType, launchContext: [String: RenderValue],
        openedByUser: Bool
    ) throws {
        throw ExtensionHostError.unsupported("launch")
    }

    func launch(_ link: ExtensionDeepLink, openedByUser: Bool) throws {
        throw ExtensionHostError.unsupported("launch")
    }

    func createQuicklink(
        name: String, link: String, application: RenderValue?, icon: RenderValue?
    ) throws {
        createdQuicklink = (name, link, application, icon)
    }

    func toggleQuickLook(path: String, title: String?) {
        toggledQuickLook = (path, title)
    }
}

@MainActor
struct ExtensionActionBridgeTests {
    private func makeBridge(_ spy: ExtensionActionContextSpy, scratch: ScratchDirectory)
        -> ExtensionHostBridge
    {
        let bridge = ExtensionHostBridge(
            clipboardStore: ClipboardStore(directory: scratch.url, opensDatabase: false))
        bridge.context = spy
        return bridge
    }

    @Test func createQuicklinkForwardsPrefilledFields() async throws {
        let scratch = try ScratchDirectory("extension-actions")
        let spy = ExtensionActionContextSpy(storage: ExtensionStorage(directory: scratch.url))
        let bridge = makeBridge(spy, scratch: scratch)
        _ = try await bridge.perform(
            api: "action", method: "createQuicklink",
            arguments: [
                .object([
                    "name": .string("Search"),
                    "link": .string("https://example.com/?q={Query}"),
                    "application": .string("Finder"),
                    "icon": .string("link-16"),
                ])
            ])
        let created = try #require(spy.createdQuicklink)
        #expect(created.name == "Search")
        #expect(created.link == "https://example.com/?q={Query}")
        #expect(created.application == .string("Finder"))
        #expect(created.icon == .string("link-16"))
    }

    @Test func createQuicklinkRequiresALink() async throws {
        let scratch = try ScratchDirectory("extension-actions-link")
        let spy = ExtensionActionContextSpy(storage: ExtensionStorage(directory: scratch.url))
        let bridge = makeBridge(spy, scratch: scratch)
        await #expect(throws: ExtensionHostError.self) {
            _ = try await bridge.perform(
                api: "action", method: "createQuicklink",
                arguments: [.object(["name": .string("No link")])])
        }
    }

    @Test func toggleQuickLookForwardsPathAndTitle() async throws {
        let scratch = try ScratchDirectory("extension-actions-look")
        let spy = ExtensionActionContextSpy(storage: ExtensionStorage(directory: scratch.url))
        let bridge = makeBridge(spy, scratch: scratch)
        _ = try await bridge.perform(
            api: "action", method: "toggleQuickLook",
            arguments: [.string("/tmp/photo.png"), .string("Photo")])
        let toggled = try #require(spy.toggledQuickLook)
        #expect(toggled.path == "/tmp/photo.png")
        #expect(toggled.title == "Photo")
    }

    @Test func toggleQuickLookRejectsBackgroundAndMissingPaths() async throws {
        let scratch = try ScratchDirectory("extension-actions-look-invalid")
        let spy = ExtensionActionContextSpy(storage: ExtensionStorage(directory: scratch.url))
        let bridge = makeBridge(spy, scratch: scratch)
        spy.activeLaunchType = .background
        await #expect(throws: ExtensionHostError.self) {
            _ = try await bridge.perform(
                api: "action", method: "toggleQuickLook", arguments: [.string("/tmp/photo.png")])
        }
        spy.activeLaunchType = .userInitiated
        await #expect(throws: ExtensionHostError.self) {
            _ = try await bridge.perform(api: "action", method: "toggleQuickLook", arguments: [])
        }
        await #expect(throws: ExtensionHostError.self) {
            _ = try await bridge.perform(
                api: "action", method: "toggleQuickLook", arguments: [.string("")])
        }
        #expect(spy.toggledQuickLook == nil)
    }

    @Test func backgroundRunsCannotOpenTheQuicklinkEditor() async throws {
        let scratch = try ScratchDirectory("extension-actions-background")
        let spy = ExtensionActionContextSpy(storage: ExtensionStorage(directory: scratch.url))
        spy.activeLaunchType = .background
        let bridge = makeBridge(spy, scratch: scratch)
        await #expect(throws: ExtensionHostError.self) {
            _ = try await bridge.perform(
                api: "action", method: "createQuicklink",
                arguments: [.object(["link": .string("https://example.com")])])
        }
    }

    @Test func quicklinkIconMapsToItsSystemSymbol() {
        #expect(ExtensionImage.quicklinkSymbol(for: .string("link-16")) == "link")
        #expect(ExtensionImage.quicklinkSymbol(for: .string("folder-16")) == "folder")
        #expect(ExtensionImage.quicklinkSymbol(for: .string("/tmp/icon.png")) == nil)
    }
}
