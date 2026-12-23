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
