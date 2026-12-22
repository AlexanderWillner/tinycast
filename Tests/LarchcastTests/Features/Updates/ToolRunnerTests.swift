import Foundation
import Testing

@testable import Larchcast

struct ToolRunnerTests {
    @Test func standardInputReachesTheTool() async throws {
        let echoed = try await ToolRunner.run(
            URL(fileURLWithPath: "/bin/cat"), ["-"], standardInput: Data("on".utf8))
        #expect(echoed.output == "on")
        #expect(echoed.succeeded)
    }

    @Test func aToolThatNeverReadsStillFinishes() async throws {
        // Well past a pipe's buffer: the write outlives the tool and must fail rather than SIGPIPE.
        let ignored = try await ToolRunner.run(
            URL(fileURLWithPath: "/usr/bin/true"), [],
            standardInput: Data(count: 4_000_000))
        #expect(ignored.succeeded)
    }

    @Test func inputLargerThanThePipeBufferArrivesWhole() async throws {
        let large = Data(repeating: 0x61, count: 1_000_000)
        let drained = try await ToolRunner.run(
            URL(fileURLWithPath: "/bin/cat"), ["-"], standardInput: large)
        #expect(drained.output.utf8.count == large.count)
    }
}
