import Foundation

/// When an automatic extension update may run and how long the next cycle waits.
enum ExtensionAutoUpdatePolicy {
    enum Outcome: Equatable {
        case settled
        case failed
        case busy
    }

    /// Keeps the first check clear of the login rush.
    static let startupDelay = Duration.seconds(30)

    static func canRun(
        commandRunning: Bool, backgroundRefreshRunning: Bool, updateRunning: Bool
    ) -> Bool {
        !commandRunning && !backgroundRefreshRunning && !updateRunning
    }

    static func delay(after outcome: Outcome) -> TimeInterval {
        switch outcome {
        case .settled: 12 * 3600
        case .failed: 2 * 3600
        case .busy: 10 * 60
        }
    }

    /// Both manual and automatic replacements are bound to the installation they started from.
    static func allowsInstall(
        automatic: Bool, enabled: Bool, autoUpdatesEnabled: Bool, idle: Bool,
        hasListing: Bool, isInstalled: Bool
    ) -> Bool {
        guard enabled, hasListing, isInstalled else { return false }
        return !automatic || (autoUpdatesEnabled && idle)
    }
}
