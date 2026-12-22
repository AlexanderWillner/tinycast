import Foundation
import Testing

@testable import Larchcast

extension MCPSuite {
    @MainActor
    @Suite("Protocol")
    struct MCPTests {
        // MARK: Framing

        /// A server that never sees `"jsonrpc"` answers with an error instead of a result.
        @Test func aRequestNamesTheProtocolAndOmitsAbsentParams() throws {
            let data = try MCPProtocol.request(id: 7, method: "tools/list")
            let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            #expect(object["jsonrpc"] as? String == "2.0")
            #expect(object["id"] as? Int == 7)
            #expect(object["params"] == nil)
            #expect(data.last != 0x0A, "an HTTP body is not newline-terminated")
        }

        @Test func aStdioMessageEndsInTheNewlineThatFramesIt() throws {
            let framed = try MCPProtocol.request(
                id: 1, method: "initialize", params: ["a": 1], newlineTerminated: true)
            #expect(framed.last == 0x0A)
        }

        @Test func aNotificationCarriesNoID() throws {
            let data = try MCPProtocol.notification(method: "notifications/initialized")
            let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            #expect(object["id"] == nil)
        }

        // MARK: Parsing

        nonisolated private static let parsedMessages: [(String, MCPProtocol.Message)] = [
            (
                #"{"jsonrpc":"2.0","id":3,"result":{"ok":true}}"#,
                .response(id: 3, result: .object(["ok": .bool(true)]))
            ),
            (
                #"{"jsonrpc":"2.0","id":3,"error":{"code":-1,"message":"nope"}}"#,
                .failure(id: 3, message: "nope")
            ),
            (
                #"{"jsonrpc":"2.0","method":"notifications/tools/list_changed"}"#,
                .notification(method: "notifications/tools/list_changed", params: .object([:]))
            ),
            (
                #"{"jsonrpc":"2.0","id":"a1","method":"sampling/createMessage"}"#,
                .request(id: .string("a1"), method: "sampling/createMessage")
            ),
            ("not json", .invalid)
        ]

        /// A server request keeps its string id so the decline can address it.
        @Test(arguments: parsedMessages)
        func parsingTellsRepliesRequestsAndNotificationsApart(_ wire: String, _ expected: MCPProtocol.Message)
        {
            #expect(MCPProtocol.parse(Data(wire.utf8)) == expected)
        }

        // MARK: Handles

        @Test(arguments: [("GitHub Issues", "github-issues"), ("  ", "server")])
        func aNameBecomesAHandle(_ name: String, _ slug: String) {
            #expect(MCPSlug.normalize(name) == slug)
        }

        @Test func punctuationNeverReachesAHandle() {
            #expect(
                MCPSlug.normalize("Files!! & Folders").allSatisfy {
                    $0.isLowercase || $0.isNumber || $0 == "-"
                })
        }

        @Test func aHandleStaysTypeable() {
            #expect(MCPSlug.normalize(String(repeating: "a", count: 60)).count <= MCPSlug.maxLength)
        }

        @Test(
            arguments: [(["github"], "github-2"), (["github", "github-2"], "github-3")]
                as [(Set<String>, String)]
        )
        func aTakenHandleIsSuffixedRatherThanRefused(_ existing: Set<String>, _ slug: String) {
            #expect(MCPSlug.make(from: "github", existing: existing) == slug)
        }

        // MARK: Tool names

        @Test func aToolNameIsTheHandleTheSeparatorAndTheTool() throws {
            let wire = MCPToolName.compose(slug: "github", tool: "search_issues")
            #expect(wire == "github__search_issues")
            let parsed = try #require(MCPToolName.parse(wire))
            #expect(parsed.slug == "github")
            #expect(parsed.tool == "search_issues")
        }

        @Test func aNameWithoutTheSeparatorIsNotOurs() {
            #expect(MCPToolName.parse("plain_name") == nil)
        }

        @Test func aToolNameUsesOnlyCharactersBothProvidersAccept() {
            let awkward = MCPToolName.compose(slug: "github", tool: "search issues/now")
            #expect(
                awkward.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") })
        }

        /// The handle is the half that survives a trim, because it is what routes the call.
        @Test func aLongToolNameIsTrimmedToTheTighterCapButKeepsItsHandle() {
            let long = MCPToolName.compose(slug: "github", tool: String(repeating: "x", count: 200))
            #expect(long.count <= MCPToolName.maxLength)
            #expect(MCPToolName.parse(long)?.slug == "github")
        }

        // MARK: Tool lists

        @Test func aListedToolWithoutANameIsDroppedAndTheRestAreRoutable() throws {
            let listed = JSONValue([
                "tools": [
                    ["name": "read_file", "description": "Reads", "inputSchema": ["type": "object"]],
                    ["description": "no name here"],
                    ["name": "write_file"]
                ]
            ])
            let tools = MCPTool.list(listed, serverID: UUID(), serverSlug: "fs", serverTitle: "Files")
            #expect(tools.count == 2)
            let first = try #require(tools.first)
            #expect(first.wireName == "fs__read_file")
            #expect(tools.last?.inputSchema.objectValue?["type"]?.stringValue == "object")
            #expect(first.aiTool.origin == "Files", "the transcript pair travels with the tool")
            #expect(first.aiTool.title == "read_file")
        }

        // MARK: Output

        @Test func textBlocksJoinInOrder() {
            let output = MCPToolOutput.flatten(
                JSONValue(["content": [["type": "text", "text": "one"], ["type": "text", "text": "two"]]]))
            #expect(output.content == "one\ntwo")
            #expect(!output.isError)
        }

        @Test func aToolsOwnFailureStaysMarked() {
            let output = MCPToolOutput.flatten(
                JSONValue(["isError": true, "content": [["type": "text", "text": "denied"]]]))
            #expect(output.isError)
        }

        @Test func aPictureIsNamedRatherThanInlined() {
            let output = MCPToolOutput.flatten(JSONValue(["content": [["type": "image", "data": "…"]]]))
            #expect(output.content.contains("omitted"))
        }

        @Test func structuredOnlyOutputIsReadAsJSON() {
            #expect(
                MCPToolOutput.flatten(JSONValue(["structuredContent": ["count": 2]])).content.contains(
                    "count"))
        }

        @Test func anEmptyAnswerStillSaysSomething() {
            #expect(!MCPToolOutput.flatten(JSONValue([:])).content.isEmpty)
        }

        // MARK: Trust

        nonisolated private static let trustVerdicts: [(MCPTrust, Bool, MCPTrustPolicy.Verdict)] = [
            (.never, true, .refuse), (.always, false, .allow), (.ask, false, .ask), (.ask, true, .allow)
        ]

        @Test(arguments: trustVerdicts)
        func trustDecidesFromStandingAndChatGrants(
            _ trust: MCPTrust, _ grantedForChat: Bool, _ verdict: MCPTrustPolicy.Verdict
        ) {
            #expect(MCPTrustPolicy.decide(trust: trust, isGrantedForChat: grantedForChat) == verdict)
        }

        // MARK: Addressing

        nonisolated private static let addresses: [(text: String, slug: String?, rest: String)] = [
            ("@github list my issues", "github", "list my issues"),
            ("@GitHub hello", "github", "hello"),
            ("@nosuch hello", nil, "@nosuch hello"),
            ("email me @github", nil, "email me @github"),
            ("@", nil, "@"),
            ("@files", "files", "")
        ]

        @Test(arguments: addresses)
        func addressingTakesOnlyALeadingKnownHandle(_ text: String, _ slug: String?, _ rest: String) {
            let address = MCPComposerAddress.parse(text, slugs: ["github", "files"])
            #expect(address.slug == slug)
            #expect(address.rest == rest)
        }

        // MARK: Settings

        @Test func serversMayShareANameButNeverAHandle() throws {
            let scratch = try ScratchDefaults("mcp")
            let store = MCPSettingsStore(defaults: scratch.defaults)
            store.save(
                MCPServer(name: "GitHub", transport: .http(url: "https://x/mcp", headerName: "Authorization"))
            )
            store.save(
                MCPServer(
                    name: "GitHub", transport: .stdio(command: "npx", arguments: [], environmentKeys: [])))
            #expect(store.servers.count == 2)
            #expect(Set(store.servers.map(\.slug)).count == 2, "or `@slug` would name both")
        }

        @Test func savingAnExistingServerUpdatesItAndSurvivesARelaunch() throws {
            let scratch = try ScratchDefaults("mcp")
            let store = MCPSettingsStore(defaults: scratch.defaults)
            store.save(
                MCPServer(name: "GitHub", transport: .http(url: "https://x/mcp", headerName: "Authorization"))
            )
            store.save(
                MCPServer(
                    name: "Files", transport: .stdio(command: "npx", arguments: [], environmentKeys: [])))
            var edited = try #require(store.servers.first)
            edited.trust = .always
            store.save(edited)
            #expect(store.servers.count == 2)
            #expect(store.server(id: edited.id)?.trust == .always)

            let reloaded = MCPSettingsStore(defaults: scratch.defaults)
            #expect(reloaded.servers.map(\.slug) == store.servers.map(\.slug))
            #expect(reloaded.server(id: edited.id)?.slug == "github")
        }

        @Test func removalTakesExactlyOne() throws {
            let scratch = try ScratchDefaults("mcp")
            let store = MCPSettingsStore(defaults: scratch.defaults)
            let kept = MCPServer(
                name: "GitHub", transport: .http(url: "https://x/mcp", headerName: "Authorization"))
            let removed = MCPServer(
                name: "Files", transport: .stdio(command: "npx", arguments: [], environmentKeys: []))
            store.save(kept)
            store.save(removed)
            store.remove(id: removed.id)
            #expect(store.servers.map(\.id) == [kept.id])
        }

        // MARK: What a CLI is handed

        @Test func anOAuthServerLendsItsTokenAsTheHeaderLarchcastWouldSend() {
            var remote = MCPServer(
                name: "Linear", slug: "linear",
                transport: .http(url: "https://mcp.linear.app/mcp", headerName: "Authorization"))
            remote.oauth = true
            #expect(
                remote.toolServer(headerValue: "", environment: [:], bearerToken: "tok-9")?.transport
                    == .url(
                        "https://mcp.linear.app/mcp", headerName: "Authorization", headerValue: "Bearer tok-9"
                    ))
            #expect(
                remote.toolServer(headerValue: "", environment: [:], bearerToken: nil) == nil,
                "an OAuth server nobody is signed into is not offered at all")
        }

        @Test func aLentTokenAlwaysGoesAsAuthorizationWhateverHeaderWasSetBefore() {
            var switched = MCPServer(
                name: "Switched", slug: "switched",
                transport: .http(url: "https://switched.example/mcp", headerName: "X-Api-Key"))
            switched.oauth = true
            #expect(
                switched.toolServer(headerValue: "stale", environment: [:], bearerToken: "tok-1")?.transport
                    == .url(
                        "https://switched.example/mcp", headerName: "Authorization",
                        headerValue: "Bearer tok-1"))
        }

        @Test func aServerThatNeedsNoCredentialIsOfferedWithNoHeaderToSend() {
            let open = MCPServer(
                name: "Open", slug: "open",
                transport: .http(url: "https://open.example/mcp", headerName: "Authorization"))
            #expect(
                open.toolServer(headerValue: "", environment: [:], bearerToken: nil)?.transport
                    == .url("https://open.example/mcp", headerName: "Authorization", headerValue: ""))
        }

        @Test func aHeaderAuthenticatedServerCarriesItsOwnTrimmedNameAndValue() {
            let header = MCPServer(
                name: "Notes", slug: "notes",
                transport: .http(url: "https://notes.example/mcp", headerName: " X-Api-Key "))
            #expect(
                header.toolServer(headerValue: "k1", environment: [:], bearerToken: nil)?.transport
                    == .url("https://notes.example/mcp", headerName: "X-Api-Key", headerValue: "k1"))
        }

        @Test func aLocalServerTakesOnlyTheVariablesItDeclared() throws {
            let local = MCPServer(
                name: "Files", slug: "files",
                transport: .stdio(command: "/bin/node", arguments: ["s.js"], environmentKeys: ["API_KEY"]))
            let server = try #require(
                local.toolServer(
                    headerValue: "", environment: ["API_KEY": "s3cret", "OTHER": "x"], bearerToken: nil))
            #expect(
                server.transport
                    == .command(path: "/bin/node", arguments: ["s.js"], environment: ["API_KEY": "s3cret"]))
        }

        /// A transcript row is written from the handle and title, so both kinds keep them.
        @Test(arguments: [
            MCPTransportKind.http(url: "https://notes.example/mcp", headerName: "X-Api-Key"),
            .stdio(command: "/bin/node", arguments: [], environmentKeys: [])
        ])
        func bothKindsKeepTheHandleAndTitleATranscriptRowShows(_ transport: MCPTransportKind) throws {
            let server = try #require(
                MCPServer(name: "Notes", slug: "notes", transport: transport)
                    .toolServer(headerValue: "", environment: [:], bearerToken: nil))
            #expect(server.handle == "notes")
            #expect(server.title == "Notes")
        }

        @Test func aServerWithNoCommandIsNothingACLICouldStart() {
            let empty = MCPServer(
                name: "Empty", slug: "empty",
                transport: .stdio(command: "", arguments: [], environmentKeys: []))
            #expect(empty.toolServer(headerValue: "", environment: [:], bearerToken: nil) == nil)
        }

        // MARK: Which copy runs

        nonisolated private static let copies: [(MCPTransportKind, cliRoute: Bool, runsHere: Bool)] = [
            (.stdio(command: "/bin/node", arguments: [], environmentKeys: []), false, true),
            (.stdio(command: "/bin/node", arguments: [], environmentKeys: []), true, false),
            (.http(url: "https://mcp.linear.app/mcp", headerName: "Authorization"), true, true)
        ]

        /// Codex and Claude start their own copy of a local server; Larchcast's would be the second.
        @Test(arguments: copies)
        func onlyOneCopyOfALocalServerRuns(_ transport: MCPTransportKind, _ cliRoute: Bool, _ runsHere: Bool)
        {
            let server = MCPServer(name: "Server", slug: "server", transport: transport)
            #expect(server.runsInLarchcast(whileCLIRouteSelected: cliRoute) == runsHere)
        }

    // MARK: Routing, handshake and import

    /// `文件` once slugged to `文件`, which sanitised to `__` and could never be routed back.
    @Test func nonASCIINamesStillMakeAHandle() {
        #expect(MCPSlug.normalize("文件") == "wen-jian", "a Chinese name is transliterated")
        #expect(MCPSlug.normalize("Café Tools") == "cafe-tools", "diacritics are stripped, not dropped")
        let mixed = MCPSlug.normalize("数据库 DB").allSatisfy { $0.isASCII }
        #expect(mixed, "a mixed name still yields an ASCII handle")
    }

    @Test func wireNamesAreLookedUpNotParsed() {
        let id = UUID()
        func tool(_ name: String, slug: String = "files") -> MCPTool {
            MCPTool(
                serverID: id, serverSlug: slug, serverTitle: "文件", name: name, description: "",
                inputSchema: .object([:]))
        }
        let long = String(repeating: "browser_navigate_and_capture_", count: 4)
        let tools = [
            tool(long + "screenshot"), tool(long + "pdf"), tool("get.file"), tool("get_file"),
            tool("读取")
        ]
        let wire = tools.map(\.wireName)
        #expect(Set(wire).count == wire.count, "trimmed or sanitised names never collide")
        #expect(wire.allSatisfy { $0.count <= MCPToolName.maxLength }, "every name fits the cap")
        #expect(
            wire.allSatisfy { name in
                name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_".contains($0)) }
            },
            "and is provider-safe")
        #expect(wire[3] == "files__get_file", "an untouched name stays readable")
        #expect(
            MCPToolName.compose(slug: "files", tool: "读取") == wire[4],
            "the same tool composes the same wire name every time")
        let routes = MCPToolRoutes(tools)
        for (index, name) in wire.enumerated() {
            #expect(
                routes.tool(named: name)?.name == tools[index].name,
                "\(name) routes back to the tool's own name, not the trimmed one")
        }
        #expect(routes.tool(named: "files__nothing") == nil, "an unknown name routes nowhere")
        // A slug saved before transliteration existed still routes, since nothing parses it.
        let legacy = tool("search", slug: "文件")
        #expect(
            MCPToolRoutes([legacy]).tool(named: legacy.wireName)?.serverSlug == "文件",
            "an old non-ASCII handle is found by lookup")
    }

    @Test func theHandshakeIsNegotiatedAndPaged() throws {
        #expect(
            MCPProtocol.negotiatedVersion(.object(["protocolVersion": .string("2024-11-05")]))
                == "2024-11-05", "an older version the server picked is held to")
        #expect(
            MCPProtocol.negotiatedVersion(.object(["protocolVersion": .string("1999-01-01")]))
                == MCPProtocol.version, "an unknown one falls back to Larchcast's own")
        #expect(MCPProtocol.negotiatedVersion(.object([:])) == MCPProtocol.version, "and so does none")
        #expect(
            MCPProtocol.nextCursor(.object(["nextCursor": .string("p2")])) == "p2",
            "a cursor asks for another page")
        #expect(
            MCPProtocol.nextCursor(.object(["nextCursor": .string("")])) == nil
                && MCPProtocol.nextCursor(.object([:])) == nil, "an empty or absent one ends the list")
        #expect(MCPProtocol.timeout(for: "initialize") == .seconds(120), "a first npx gets two minutes")
        #expect(MCPProtocol.timeout(for: "tools/call") == .seconds(300), "a tool call five")
        #expect(MCPProtocol.timeout(for: "tools/list") == .seconds(30), "anything else thirty seconds")
        let data = try MCPProtocol.reply(toRequest: .string("p1"), method: "ping")
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(
            object["id"] as? String == "p1" && object["result"] is [String: Any]
                && object["error"] == nil, "a ping is answered with an empty result")
        let declined = try JSONSerialization.jsonObject(
            with: MCPProtocol.reply(toRequest: .number(2), method: "sampling/createMessage")
        ) as? [String: Any]
        #expect(declined?["error"] != nil, "anything else is still declined")
    }

    @Test func legacyStreamsAreReadByEventName() {
        var stream = MCPEventStream()
        #expect(stream.feed(Data("event: endpoint\nda".utf8)).isEmpty, "half an event waits")
        let events = stream.feed(
            Data("ta: /messages?session=1\n\n: keepalive\n\nevent: message\r\ndata: {}\r\n\r\n".utf8))
        #expect(
            events == [
                .init(name: "endpoint", data: "/messages?session=1"), .init(name: "message", data: "{}")
            ], "named events arrive whole, comments skipped, CRLF accepted")
        let base = URL(string: "https://mcp.test:8443/sse")!
        #expect(
            MCPEventStream.endpoint("/messages?session=1", relativeTo: base)?.absoluteString
                == "https://mcp.test:8443/messages?session=1", "a relative endpoint joins the stream's")
        #expect(
            MCPEventStream.endpoint("https://evil.test/messages", relativeTo: base) == nil,
            "an endpoint on another origin is refused")
    }

    @Test func sharedConfigurationImports() throws {
        let claude = """
            {"mcpServers": {
              "filesystem": {"command": "npx",
                             "args": ["-y", "@modelcontextprotocol/server-filesystem", "/tmp"],
                             "env": {"DEBUG": "1"}},
              "linear": {"url": "https://mcp.linear.app/sse",
                         "headers": {"Authorization": "Bearer x", "X-Team": "a"}},
              "off": {"command": "uvx mcp-server-time", "disabled": true}
            }}
            """
        let entries = try MCPServerImport.parse(claude)
        #expect(entries.map(\.server.name) == ["filesystem", "linear", "off"], "every server, in order")
        #expect(
            entries[0].server.transport
                == .stdio(
                    command: "npx", arguments: ["-y", "@modelcontextprotocol/server-filesystem", "/tmp"],
                    environmentKeys: ["DEBUG"]) && entries[0].environment == ["DEBUG": "1"],
            "a command keeps its arguments and environment")
        #expect(
            entries[1].server.transport == .http(url: "https://mcp.linear.app/sse", headerName: "Authorization")
                && entries[1].headerValue == "Bearer x" && entries[1].dropped == ["header X-Team"],
            "a URL keeps its auth header and names the one it could not keep")
        #expect(
            entries[2].server.transport
                == .stdio(command: "uvx", arguments: ["mcp-server-time"], environmentKeys: [])
                && !entries[2].server.isEnabled, "a one-string command is split; disabled stays off")
        let vscode = #"{"servers": {"gh": {"type": "http", "url": "https://api.githubcopilot.com/mcp/"}}}"#
        #expect(try MCPServerImport.parse(vscode).first?.server.name == "gh", "VS Code's shape imports")
        #expect(
            try MCPServerImport.parse(#"{"command": "node", "args": ["s.js"], "name": "One"}"#)
                .first?.server.name == "One", "a single bare server imports")
        #expect(throws: MCPServerImport.Failure.notJSON) {
            _ = try MCPServerImport.parse("not json")
        }
        #expect(throws: MCPServerImport.Failure.noServers) {
            _ = try MCPServerImport.parse(#"{"mcpServers": {}}"#)
        }

        let scratch = try ScratchDefaults("mcp-import")
        let store = MCPSettingsStore(defaults: scratch.defaults)
        for entry in store.newEntries(in: entries) { store.save(entry.server) }
        #expect(store.servers.count == 3, "an import adds every new server")
        #expect(store.servers.map(\.slug).contains("filesystem"), "each under a derived handle")
        let again = try MCPServerImport.parse(claude)
        #expect(store.newEntries(in: again).isEmpty, "pasting the same JSON twice adds nothing")
        let chinese = try MCPServerImport.parse(#"{"mcpServers": {"文件": {"command": "files-mcp"}}}"#)
        for entry in store.newEntries(in: chinese) { store.save(entry.server) }
        #expect(
            store.servers.map(\.slug).contains("wen-jian"),
            "a Chinese server name imports with an ASCII handle")
        #expect(
            MCPServerImport.Summary(added: 2, skipped: 1, dropped: ["linear: header X-Team"]).message
                == "Imported 2 servers. 1 was already set up. Not kept: linear: header X-Team.",
            "the summary says what happened")
    }

    @Test func aCredentialsFailureRollsBackTheWholeImport() throws {
        let scratch = try ScratchDefaults("mcp-import-rollback")
        let store = MCPSettingsStore(defaults: scratch.defaults)
        let entries = try MCPServerImport.parse(
            """
            {"mcpServers": {
              "first": {"command": "/bin/echo", "args": ["first"], "env": {"TOKEN": "a"}},
              "second": {"command": "/bin/echo", "args": ["second"], "env": {"TOKEN": "b"}}
            }}
            """)
        let fresh = store.newEntries(in: entries)
        var saved: [UUID: MCPSecretStore.Secrets] = [:]
        var attempts = 0
        #expect(throws: MCPServerImport.Failure.credentials) {
            _ = try MCPCoordinator.stageImport(
                fresh,
                saveSecrets: { secrets, id in
                    attempts += 1
                    if attempts == 2 { throw KeychainSecretStore.StoreError.invalidEncoding }
                    saved[id] = secrets
                },
                removeSecrets: { saved[$0] = nil },
                saveServer: { store.save($0) })
        }
        #expect(store.servers.isEmpty, "a failed import leaves no server in the store")
        #expect(saved.isEmpty, "and removes the credentials saved before the failure")
        #expect(attempts == 2, "the second credential write is the one that fails")
    }
    }
}
