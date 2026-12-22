import Darwin
import Foundation
import Testing

@testable import Larchcast

struct ProcessTreeTests {
    @Test(.timeLimit(.minutes(1)))
    func membersAndReapCoverTheWholeTree() async throws {
        let scratch = try ScratchDirectory("process-tree")
        let pidFile = scratch.url.appending(path: "child.pid")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.environment = ProcessInfo.processInfo.environment.merging(
            ["CHILD_PID_FILE": pidFile.path]
        ) { _, new in new }
        process.arguments = ["-c", #"sleep 30 & echo $! > "$CHILD_PID_FILE"; wait"#]
        try process.run()
        defer { if process.isRunning { process.terminate() } }

        let child = try await waitForChildPID(in: pidFile)
        defer { kill(child, SIGKILL) }
        let members = ProcessTree.members(under: process.processIdentifier)
        let member = try #require(members.first { $0.pid == child })

        ProcessTree.reap(members, root: process)
        for _ in 0..<100 {
            if !process.isRunning, !ProcessTree.isAlive(member) { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(!process.isRunning, "the root helper stops")
        #expect(!ProcessTree.isAlive(member), "the child process stops with it")
    }

    @Test(.timeLimit(.minutes(1)))
    func reapStopsDescendantsSpawnedDuringGrace() async throws {
        let scratch = try ScratchDirectory("process-tree-late")
        let pidFile = scratch.url.appending(path: "late.pid")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.environment = ProcessInfo.processInfo.environment.merging(
            ["LATE_PID_FILE": pidFile.path]
        ) { _, new in new }
        process.arguments = [
            "-c",
            #"trap 'sleep 0.2; sleep 30 & echo $! > "$LATE_PID_FILE"; wait' TERM; while true; do sleep 0.1; done"#,
        ]
        try process.run()
        defer { if process.isRunning { process.terminate() } }

        ProcessTree.reap([], root: process)
        let lateChild = try await waitForChildPID(in: pidFile)
        defer { kill(lateChild, SIGKILL) }
        for _ in 0..<120 {
            if !process.isRunning, kill(lateChild, 0) != 0 { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(!process.isRunning, "the root helper stops")
        #expect(kill(lateChild, 0) != 0, "a descendant spawned during the grace period is stopped too")
    }

    @Test(.timeLimit(.minutes(1)))
    func reapStopsDescendantsSpawnedAfterTheRootExits() async throws {
        let scratch = try ScratchDirectory("process-tree-orphan")
        let childPIDFile = scratch.url.appending(path: "child.pid")
        let grandchildPIDFile = scratch.url.appending(path: "grandchild.pid")
        let childScript = scratch.url.appending(path: "child.sh")
        try """
        trap 'sleep 0.8; sleep 30 & echo $! > "$GRANDCHILD_PID_FILE"; wait' TERM
        while true; do sleep 0.1; done
        """.write(to: childScript, atomically: true, encoding: .utf8)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.environment = ProcessInfo.processInfo.environment.merging(
            [
                "CHILD_SCRIPT": childScript.path,
                "CHILD_PID_FILE": childPIDFile.path,
                "GRANDCHILD_PID_FILE": grandchildPIDFile.path,
            ]
        ) { _, new in new }
        process.arguments = [
            "-c",
            #"/bin/sh "$CHILD_SCRIPT" & echo $! > "$CHILD_PID_FILE"; trap 'exit 0' TERM; while true; do sleep 0.1; done"#,
        ]
        try process.run()
        defer { if process.isRunning { process.terminate() } }

        let childPID = try await waitForChildPID(in: childPIDFile)
        defer { kill(childPID, SIGKILL) }
        let members = ProcessTree.members(under: process.processIdentifier)
        let child = try #require(members.first { $0.pid == childPID })

        ProcessTree.reap(members, root: process)
        let grandchildPID = try await waitForChildPID(in: grandchildPIDFile)
        defer { kill(grandchildPID, SIGKILL) }
        for _ in 0..<120 {
            if !process.isRunning, !ProcessTree.isAlive(child), kill(grandchildPID, 0) != 0 { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(!process.isRunning, "the root helper stops")
        #expect(!ProcessTree.isAlive(child), "the recorded descendant stops")
        #expect(kill(grandchildPID, 0) != 0, "a descendant spawned after the root exits is stopped too")
    }

    private func waitForChildPID(in file: URL) async throws -> pid_t {
        for _ in 0..<100 {
            if let text = try? String(contentsOf: file, encoding: .utf8),
                let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
            {
                return pid
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw MissingChildError()
    }

    private struct MissingChildError: Error {}
}
