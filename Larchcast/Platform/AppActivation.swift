import AppKit

/// Makes this app active when the palette, a non-activating panel, never made it so.
@MainActor
enum AppActivation {
    /// A reopen LaunchServices sends for our own request, which `handleReopen` must not act on.
    private static var awaitingOwnReopen = false
    private static var pending: [() -> Void] = []
    private static var observer: NotificationToken?
    private static var timeoutTask: Task<Void, Never>?
    private static var reopenResetTask: Task<Void, Never>?
    private static var generation = 0

    /// Runs `action` once active, or after a second if macOS still refuses.
    static func ensureActive(then action: @escaping () -> Void = {}) {
        if NSApp.isActive {
            action()
            return
        }
        pending.append(action)
        guard observer == nil else { return }
        generation += 1
        let current = generation
        observer = NotificationToken(
            NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { _ in
                Task { @MainActor in finish(generation: current) }
            }, center: .default)
        scheduleGiveUp(generation: current)
        guard ProcessRole.current == .main else {
            NSApp.activate()
            return
        }
        // `activate()` is refused while another app is frontmost; asking LaunchServices is not.
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = false
        awaitingOwnReopen = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
        reopenResetTask?.cancel()
        reopenResetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            awaitingOwnReopen = false
        }
    }

    /// True once for the reopen our own `openApplication` caused.
    static func consumeOwnReopen() -> Bool {
        guard awaitingOwnReopen,
            let event = NSAppleEventManager.shared().currentAppleEvent,
            let senderPID = event.attributeDescriptor(forKeyword: keySenderPIDAttr)?.int32Value,
            senderPID == getpid()
        else { return false }
        awaitingOwnReopen = false
        reopenResetTask?.cancel()
        reopenResetTask = nil
        return true
    }

    private static func scheduleGiveUp(generation: Int) {
        timeoutTask?.cancel()
        timeoutTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            finish(generation: generation)
        }
    }

    private static func finish(generation: Int) {
        guard generation == self.generation else { return }
        self.generation += 1
        timeoutTask?.cancel()
        timeoutTask = nil
        observer = nil
        let actions = pending
        pending = []
        actions.forEach { $0() }
    }
}
