import Darwin
import Foundation
import Testing

@testable import Larchcast

/// The synchronous fs host keeps non-blocking and lock flags Node passes through, without
/// blocking the JS queue.
struct ExtensionNodeShimsTests {
    private func perform(_ shims: ExtensionNodeShims, _ method: String, _ arguments: [Any]) throws
        -> [String: Any]
    {
        let data = try JSONSerialization.data(withJSONObject: arguments)
        let response = shims.perform(
            api: "fs", method: method, argsJSON: String(decoding: data, as: UTF8.self))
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
}
