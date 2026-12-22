import Darwin
import Foundation
import Testing

@testable import Larchcast

/// The synchronous fs host keeps non-blocking and lock flags Node passes through, without
/// blocking the JS queue.
struct ExtensionNodeShimsTests {
    private func perform(
        _ shims: ExtensionNodeShims, _ method: String, _ arguments: [Any]
    ) throws
        -> [String: Any]
    {
        try perform(shims, api: "fs", method: method, arguments: arguments)
    }

    private func perform(
        _ shims: ExtensionNodeShims, api: String, method: String, arguments: [Any]
    ) throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: arguments)
        let response = shims.perform(
            api: api, method: method, argsJSON: String(decoding: data, as: UTF8.self))
        return try #require(
            try JSONSerialization.jsonObject(with: Data(response.utf8)) as? [String: Any])
    }

    @Test func aNonBlockingExclusiveLockRefusesAContendingOpenAndClosesCleanly() throws {
        let scratch = try ScratchDirectory("node-shims-lock")
        let path = scratch.url.appending(path: "oauth-session").path
        let shims = ExtensionNodeShims()
        let flags = Int(O_CREAT | O_RDWR | O_NONBLOCK | O_NOFOLLOW | O_EXLOCK)
        let first = try perform(shims, "open", [path, flags, 0o600])
        #expect(first["ok"] as? Bool == true, "\(first)")
        let fd = try #require((first["value"] as? NSNumber)?.int32Value)

        let second = try perform(shims, "open", [path, flags, 0o600])
        if second["ok"] as? Bool == true,
            let secondFD = (second["value"] as? NSNumber)?.int32Value
        {
            _ = try perform(shims, "close", [secondFD])
        }
        #expect(second["ok"] as? Bool == false, "a held non-blocking lock refuses a second open")
        #expect(
            ["EAGAIN", "EWOULDBLOCK"].contains(second["code"] as? String ?? ""),
            "with Node's contention error: \(second)")

        let close = try perform(shims, "close", [fd])
        #expect(close["ok"] as? Bool == true, "\(close)")
        let again = try perform(shims, "close", [fd])
        #expect(again["ok"] as? Bool == false, "closing twice reports the closed descriptor")
        #expect(again["code"] as? String == "EBADF", "\(again)")

        let reopened = try perform(shims, "open", [path, flags, 0o600])
        #expect(reopened["ok"] as? Bool == true, "the file can open again once the lock is released")
        if let reopenedFD = (reopened["value"] as? NSNumber)?.int32Value {
            _ = try perform(shims, "close", [reopenedFD])
        }
        shims.closeFiles()
    }

    @Test func aBlockingLockFlagIsRefusedWithoutOpeningTheFile() throws {
        let scratch = try ScratchDirectory("node-shims-blocking-lock")
        let path = scratch.url.appending(path: "blocking-session").path
        let shims = ExtensionNodeShims()
        let flags = Int(O_CREAT | O_RDWR | O_EXLOCK)
        let denied = try perform(shims, "open", [path, flags, 0o600])
        #expect(denied["ok"] as? Bool == false, "a blocking lock is refused instead of stalling")
        #expect(denied["code"] as? String == "EINVAL", "\(denied)")
        #expect(!FileManager.default.fileExists(atPath: path), "and nothing was created")
    }

    @Test func aFIFOOpensWithoutABlockingWriter() throws {
        let scratch = try ScratchDirectory("node-shims-fifo")
        let fifo = scratch.url.appending(path: "pipe").path
        #expect(Darwin.mkfifo(fifo, 0o600) == 0, "the fixture made a FIFO")
        let shims = ExtensionNodeShims()
        let flags = Int(O_RDONLY | O_NONBLOCK)
        let opened = try perform(shims, "open", [fifo, flags, 0])
        #expect(opened["ok"] as? Bool == true, "a non-blocking FIFO opens without a writer: \(opened)")
        if let fd = (opened["value"] as? NSNumber)?.int32Value {
            _ = try perform(shims, "close", [fd])
        }
        shims.closeFiles()
    }

    @Test func aChildsOwnPathResolvesItsBareExecutableFirst() throws {
        let scratch = try ScratchDirectory("node-shims-path")
        let helper = scratch.url.appending(path: "sh")
        try Data("#!/bin/sh\necho custom-path\n".utf8).write(to: helper)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper.path)

        #expect(
            ExtensionAsyncProcess.resolveExecutable("sh", searchPath: scratch.url.path)?.path
                == helper.path)
        #expect(
            ExtensionAsyncProcess.resolveExecutable("sh", searchPath: nil)?.path != helper.path)

        let result = try perform(
            ExtensionNodeShims(), api: "proc", method: "run",
            arguments: [
                [
                    "shell": false, "command": "sh", "args": [],
                    "env": ["PATH": scratch.url.path]
                ]
            ])
        #expect(result["ok"] as? Bool == true, "\(result)")
        let value = try #require(result["value"] as? [String: Any])
        #expect(value["status"] as? Int == 0, "\(value)")
        let stdout = try #require(value["stdout"] as? String)
        #expect(
            String(data: try #require(Data(base64Encoded: stdout)), encoding: .utf8)
                == "custom-path\n")
    }

    @Test func relativeChildPathEntriesResolveAgainstChildWorkingDirectory() throws {
        let scratch = try ScratchDirectory("node-shims-relative-path")
        let child = scratch.url.appending(path: "child")
        let bin = child.appending(path: "bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let helper = bin.appending(path: "larchcast-relative-helper")
        try Data("#!/bin/sh\necho relative-ok\n".utf8).write(to: helper)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper.path)

        let result = try perform(
            ExtensionNodeShims(), api: "proc", method: "run",
            arguments: [
                [
                    "shell": false, "command": "larchcast-relative-helper", "args": [],
                    "cwd": child.path, "env": ["PATH": "bin"]
                ]
            ])
        #expect(result["ok"] as? Bool == true, "\(result)")
        let value = try #require(result["value"] as? [String: Any])
        #expect(value["status"] as? Int == 0, "\(value)")
        let stdout = try #require(value["stdout"] as? String)
        #expect(
            String(data: try #require(Data(base64Encoded: stdout)), encoding: .utf8)
                == "relative-ok\n")
    }

    @Test func aDirectoryInPathIsNotResolvedAsAnExecutable() throws {
        let scratch = try ScratchDirectory("node-shims-path-directory")
        let directory = scratch.url.appending(path: "sh")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let resolved = ExtensionAsyncProcess.resolveExecutable(
            "sh", searchPath: scratch.url.path)?.path
        #expect(resolved != directory.path)
        #expect(resolved != nil)
    }

    @Test func aMissingExecutableReportsNodeSpawnFieldsForRunAndStart() throws {
        let shims = ExtensionNodeShims()
        let missing = "/no-such-larchcast-fixture-\(UUID().uuidString)"
        for (method, operation) in [("run", "spawnSync"), ("start", "spawn")] {
            let result = try perform(
                shims, api: "proc", method: method,
                arguments: [["shell": false, "command": missing, "args": ["hello"]]])
            #expect(result["ok"] as? Bool == false, "\(result)")
            #expect(result["code"] as? String == "ENOENT", "\(result)")
            #expect((result["errno"] as? NSNumber)?.intValue == -2, "\(result)")
            #expect(result["syscall"] as? String == "\(operation) \(missing)", "\(result)")
            #expect(result["path"] as? String == missing, "\(result)")
            #expect(result["spawnargs"] as? [String] == ["hello"], "\(result)")
            #expect(result["error"] as? String == "\(operation) \(missing) ENOENT", "\(result)")
        }
    }
}
