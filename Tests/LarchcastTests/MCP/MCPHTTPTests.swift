import Foundation
import Testing

@testable import Larchcast

/// A remote server end to end over both HTTP shapes: Streamable HTTP (JSON and an SSE stream left
/// open), the 2024-11-05 HTTP+SSE fallback, version negotiation, session expiry, paging and routing.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct MCPHTTPTests {
    @Test func aJSONServerHandshakesInOrder() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/json/mcp")
        defer { connection.stop() }
        await connection.start()
        #expect(connection.status == .ready(tools: 2), "a JSON server lists its tools")
        let stats = try await stub.stats()
        #expect(stats["listBeforeInitialized"] == 0, "initialized is on the server before tools/list")
        #expect(stats["versionMismatches"] == 0, "every request names the negotiated version")
        let answer = try await connection.call("tool_1", arguments: .object(["a": .number(1)]))
        #expect(answer.0 == #"tool_1:{"a":1}"#, "a call reaches the tool by its own name")
    }

    @Test func aFailedInitializedNotificationFailsTheHandshake() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/notify-fails/mcp")
        defer { connection.stop() }
        await connection.start()
        guard case .failed(let message) = connection.status else {
            Issue.record("a failed initialized notification must fail the connection: \(connection.status)")
            return
        }
        #expect(message.contains("500"), "and names the HTTP failure: \(message)")
    }

    @Test func anSSEAnswerIsReadBeforeTheStreamCloses() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/sse-open/mcp")
        defer { connection.stop() }
        let started = ContinuousClock.now
        await connection.start()
        #expect(connection.status == .ready(tools: 2), "an SSE answer is read as it arrives")
        let answer = try await connection.call("tool_0", arguments: .object([:]))
        #expect(answer.0 == "tool_0:{}", "and a call on a stream left open still returns")
        #expect(
            ContinuousClock.now - started < .seconds(10),
            "without waiting for the server to close the stream")
        #expect(
            try await stub.waitForStats { ($0["pings"] ?? 0) >= 1 },
            "a ping mid-answer is answered")
    }

    @Test func anOlderProtocolVersionIsHeldTo() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/old/mcp")
        defer { connection.stop() }
        await connection.start()
        #expect(connection.status.isReady, "a 2024-11-05 server connects")
        _ = try await connection.call("tool_0", arguments: .object([:]))
        #expect(
            try await stub.stats()["versionMismatches"] == 0,
            "and every later request names the version it chose, not Larchcast's newest")
    }

    @Test func anExpiredSessionIsReopenedOnce() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/expire/mcp")
        defer { connection.stop() }
        await connection.start()
        let first = try await connection.call("tool_0", arguments: .object([:]))
        #expect(first.0 == "tool_0:{}", "the first call answers, then the server forgets the session")
        let second = try await connection.call("tool_1", arguments: .object([:]))
        #expect(second.0 == "tool_1:{}", "a 404 for the session re-initializes and retries the call")
        #expect(try await stub.stats()["initializes"] == 2, "with exactly one fresh initialize")
        #expect(connection.status.isReady, "and the connection stays ready")
    }

    @Test func everyToolPageIsListed() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/paged/mcp")
        defer { connection.stop() }
        await connection.start()
        #expect(connection.status == .ready(tools: 5), "every page of tools/list is followed")
        #expect(try await stub.stats()["listPages"] == 3, "until a page has no nextCursor")
    }

    @Test func aLegacyServerIsReachedOverSSE() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/legacy/sse")
        defer { connection.stop() }
        await connection.start()
        #expect(connection.status == .ready(tools: 2), "a 405 falls back to HTTP+SSE")
        let answer = try await connection.call("tool_1", arguments: .object(["x": .string("y")]))
        #expect(answer.0 == #"tool_1:{"x":"y"}"#, "and a call's answer comes back on the stream")
        #expect(
            try await stub.waitForStats { ($0["pings"] ?? 0) >= 1 },
            "a ping on the legacy stream is answered")
    }

    @Test func aLegacyEndpointOnAnotherOriginIsRefused() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/legacy-evil/sse")
        defer { connection.stop() }
        await connection.start()
        guard case .failed(let message) = connection.status else {
            Issue.record("an endpoint on another origin fails the connection: \(connection.status)")
            return
        }
        #expect(message.contains("another origin"), "and says why: \(message)")
    }

    @Test func aNonASCIIServerRoutesByLookup() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let server = MCPServer(
            name: "文件", slug: MCPSlug.make(from: "文件", existing: []),
            transport: .http(url: stub.base + "/json/mcp", headerName: ""))
        let manager = MCPServerManager(
            secrets: MCPSecretStore(keychain: KeychainSecretStore(scope: "mcp-http-test-\(UUID().uuidString)")))
        defer { manager.stop() }
        manager.reconcile([server])
        let id = server.id
        for await status in Observations({ @MainActor in manager.status(of: id) })
        where status.isReady || failure(in: status) != nil {
            break
        }
        #expect(manager.status(of: id).isReady, "the server becomes ready: \(manager.status(of: id))")
        let wire = manager.tools.map(\.wireName).sorted()
        #expect(
            wire == ["wen-jian__tool_0", "wen-jian__tool_1"],
            "a Chinese name gets a usable handle: \(wire)")
        let route = try #require(manager.route("wen-jian__tool_1"))
        #expect(route.tool.name == "tool_1" && route.tool.serverID == server.id, "the wire name routes back")
        let answer = try await route.connection.call("tool_1", arguments: .object([:]))
        #expect(answer.0 == "tool_1:{}", "and the call lands")
    }

    @Test func aCancelledStartDoesNotStickAtConnecting() async throws {
        let stub = try await HTTPStub()
        defer { stub.terminate() }
        let connection = stub.connection("/slow/mcp")
        defer { connection.stop() }
        let task = Task { await connection.start() }
        // The status turns connecting before the first suspension; the stub answers after 3 s.
        while connection.status == .stopped { await Task.yield() }
        #expect(connection.status == .connecting, "a slow initialize is still connecting")
        task.cancel()
        await task.value
        #expect(connection.status == .stopped, "a cancelled start goes back to stopped")
        #expect(connection.isIdle, "so the next visit to chat starts it again")
    }

    private func failure(in status: MCPServerStatus) -> String? {
        if case .failed(let message) = status { message } else { nil }
    }
}

@MainActor
private struct HTTPStub {
    let process: Process
    let base: String
    private let scratch: ScratchDirectory

    init() async throws {
        scratch = try ScratchDirectory("mcp-http")
        let script = try await NodeScript("MCP/mcp-http-stub.js", in: scratch, named: "mcp-http-stub")
        let process = Process()
        process.executableURL = script.node
        process.arguments = [script.executable.path]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let line = String(decoding: pipe.fileHandleForReading.availableData, as: UTF8.self)
        guard line.hasPrefix("ready "),
            let port = Int(line.dropFirst(6).trimmingCharacters(in: .whitespacesAndNewlines))
        else {
            process.terminate()
            throw HTTPStubError.didNotStart
        }
        self.process = process
        base = "http://127.0.0.1:\(port)"
    }

    func connection(_ path: String, name: String = "Stub") -> MCPServerConnection {
        let server = MCPServer(
            name: name, slug: MCPSlug.make(from: name, existing: []),
            transport: .http(url: base + path, headerName: ""))
        return MCPServerConnection(server: server, secrets: MCPSecretStore.Secrets())
    }

    func stats() async throws -> [String: Int] {
        let (data, _) = try await URLSession.shared.data(from: URL(string: base + "/stats")!)
        return try JSONSerialization.jsonObject(with: data) as? [String: Int] ?? [:]
    }

    func waitForStats(where condition: ([String: Int]) -> Bool) async throws -> Bool {
        let deadline = ContinuousClock.now + .seconds(3)
        while ContinuousClock.now < deadline {
            if condition(try await stats()) { return true }
            try await Task.sleep(for: .milliseconds(20))
        }
        return condition(try await stats())
    }

    func terminate() {
        process.terminate()
    }

    private enum HTTPStubError: Error {
        case didNotStart
    }
}
