import Foundation
import Testing

@testable import Larchcast

struct ExtensionAutoUpdatePolicyTests {
    @Test(arguments: [
        (false, false, false, true),
        (true, false, false, false),
        (false, true, false, false),
        (false, false, true, false),
        (true, true, true, false)
    ])
    func automaticUpdateRunsOnlyWhileIdle(
        commandRunning: Bool, backgroundRefreshRunning: Bool, updateRunning: Bool,
        expected: Bool
    ) {
        let canRun = ExtensionAutoUpdatePolicy.canRun(
            commandRunning: commandRunning,
            backgroundRefreshRunning: backgroundRefreshRunning,
            updateRunning: updateRunning)
        #expect(canRun == expected)
    }

    @Test func manualReplacementNeedsCurrentInstallation() {
        #expect(
            ExtensionAutoUpdatePolicy.allowsInstall(
                automatic: false, enabled: true, autoUpdatesEnabled: false, idle: false,
                hasListing: true, isInstalled: true))
        #expect(
            !ExtensionAutoUpdatePolicy.allowsInstall(
                automatic: false, enabled: true, autoUpdatesEnabled: false, idle: false,
                hasListing: false, isInstalled: true))
        #expect(
            !ExtensionAutoUpdatePolicy.allowsInstall(
                automatic: false, enabled: true, autoUpdatesEnabled: false, idle: false,
                hasListing: true, isInstalled: false))
        #expect(
            !ExtensionAutoUpdatePolicy.allowsInstall(
                automatic: false, enabled: false, autoUpdatesEnabled: false, idle: false,
                hasListing: true, isInstalled: true))
    }

    @Test func automaticReplacementAlsoNeedsConsentAndIdleState() {
        #expect(
            ExtensionAutoUpdatePolicy.allowsInstall(
                automatic: true, enabled: true, autoUpdatesEnabled: true, idle: true,
                hasListing: true, isInstalled: true))
        #expect(
            !ExtensionAutoUpdatePolicy.allowsInstall(
                automatic: true, enabled: true, autoUpdatesEnabled: false, idle: true,
                hasListing: true, isInstalled: true))
        #expect(
            !ExtensionAutoUpdatePolicy.allowsInstall(
                automatic: true, enabled: true, autoUpdatesEnabled: true, idle: false,
                hasListing: true, isInstalled: true))
    }

    @Test(arguments: [
        (ExtensionAutoUpdatePolicy.Outcome.settled, 12.0 * 3600),
        (.failed, 2.0 * 3600),
        (.busy, 10.0 * 60)
    ])
    func nextCycleWaitsForItsOutcome(
        _ outcome: ExtensionAutoUpdatePolicy.Outcome, _ expected: TimeInterval
    ) {
        #expect(ExtensionAutoUpdatePolicy.delay(after: outcome) == expected)
    }
}
