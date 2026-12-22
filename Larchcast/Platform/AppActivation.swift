import AppKit

/// Makes this app active when the palette, a non-activating panel, never made it so.
@MainActor
enum AppActivation {
    /// A reopen LaunchServices sends for our own request, which `handleReopen` must not act on.
    private static var awaitingOwnReopen = false
    private static var pending: [() -> Void] = []
    private static var observer: NSObjectProtocol?
    private static var timeout: DispatchWorkItem?

    /// Runs `action` once active, or after a second if macOS still refuses.
    static func ensureActive(then action: @escaping () -> Void = {}) {
        if NSApp.isActive {
            action()
            return
        }
        pending.append(action)
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { finish() }
        }
        scheduleGiveUp()
        NSApp.activate()
        // Settings' own process is handed activation by the main app instead.
        guard ProcessRole.current == .main else { return }
        // `activate()` is refused while another app is frontmost; asking LaunchServices is not.
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = false
        awaitingOwnReopen = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            MainActor.assumeIsolated { awaitingOwnReopen = false }
        }
    }

    /// True once for the reopen our own `openApplication` caused.
    static func consumeOwnReopen() -> Bool {
        guard awaitingOwnReopen else { return false }
        awaitingOwnReopen = false
        return true
    }

    private static func scheduleGiveUp() {
        timeout?.cancel()
        let item = DispatchWorkItem { MainActor.assumeIsolated { finish() } }
        timeout = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: item)
    }

    private static func finish() {
        timeout?.cancel()
        timeout = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        let actions = pending
        pending = []
        actions.forEach { $0() }
    }
}
