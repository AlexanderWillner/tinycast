import Foundation
import Synchronization
import Testing

@testable import Larchcast

/// Which of the reader's routes a Raycast extension's `AI.ask` lands on, and how creativity reaches
/// each request body.
struct RaycastAITests {
    private static let openAI = UUID()
    private static let anthropic = UUID()
    private static let router = UUID()

    static let candidates: [RaycastAIModelMatch.Candidate] = {
        let routes: [(AIModelSelection, AIProviderKind?)] = [
            (.appleIntelligence, nil),
            (.api(connection: openAI, model: "gpt-4.1", effort: nil), .openAI),
            (.api(connection: openAI, model: "gpt-4o-mini", effort: nil), .openAI),
            (.api(connection: anthropic, model: "claude-sonnet-4-5", effort: nil), .anthropic),
            (.api(connection: anthropic, model: "claude-haiku-4-5", effort: nil), .anthropic),
            (.api(connection: router, model: "deepseek/deepseek-chat", effort: nil), .openRouter),
            (.api(connection: router, model: "google/gemini-2.5-flash", effort: nil), .openRouter),
            (.claude(model: "opus", effort: nil), nil)
        ]
        return routes.map { selection, provider in
            RaycastAIModelMatch.Candidate(
                selection: selection,
                vendor: RaycastAIModelMatch.vendor(of: selection, provider: provider))
        }
    }()

    struct ModelMatchCase: CustomTestStringConvertible, Sendable {
        let requested: String?
        let fallback: AIModelSelection?
        let expected: String?
        var testDescription: String { "\(requested ?? "default") → \(expected ?? "nil")" }
    }

    static let matchCases: [ModelMatchCase] = [
        ModelMatchCase(requested: nil, fallback: .appleIntelligence, expected: AppleIntelligence.modelID),
        ModelMatchCase(
            requested: "openai-gpt-4o-mini", fallback: .appleIntelligence, expected: "gpt-4o-mini"),
        ModelMatchCase(requested: "openai-gpt-4.1", fallback: .appleIntelligence, expected: "gpt-4.1"),
        ModelMatchCase(
            requested: "openai-gpt-4.1-mini", fallback: .appleIntelligence, expected: "gpt-4o-mini"),
        ModelMatchCase(
            requested: "anthropic-claude-4-5-haiku",
            fallback: .appleIntelligence,
            expected: "claude-haiku-4-5"
        ),
        ModelMatchCase(
            requested: "anthropic-claude-sonnet-5", fallback: .appleIntelligence,
            expected: "claude-sonnet-4-5"),
        ModelMatchCase(
            requested: "google-gemini-3-flash", fallback: .appleIntelligence,
            expected: "google/gemini-2.5-flash"),
        ModelMatchCase(
            requested: "gateway-deepseek/deepseek-v4-flash",
            fallback: .appleIntelligence,
            expected: "deepseek/deepseek-chat"
        ),
        ModelMatchCase(
            requested: "perplexity-sonar", fallback: .appleIntelligence, expected: AppleIntelligence.modelID),
        ModelMatchCase(
            requested: "deepseek/deepseek-chat", fallback: .appleIntelligence,
            expected: "deepseek/deepseek-chat"),
        ModelMatchCase(
            requested: "anthropic-claude-opus-4-7", fallback: .claude(model: "opus", effort: nil),
            expected: "opus"),
        ModelMatchCase(requested: "openai-gpt-4o", fallback: nil, expected: "gpt-4o-mini")
    ]

    @Test(arguments: matchCases)
    func aRaycastModelIDLandsOnTheClosestConfiguredRoute(_ row: ModelMatchCase) {
        let picked = RaycastAIModelMatch.choose(
            requested: row.requested, candidates: Self.candidates, fallback: row.fallback)
        #expect(picked?.model == row.expected)
    }

    @Test func withNoConfiguredRouteThereIsNoAnswer() {
        #expect(
            RaycastAIModelMatch.choose(requested: "openai-gpt-4o", candidates: [], fallback: nil)
                == nil)
    }

    @Test(
        arguments: [
            ("openai_o1-o4-mini", RaycastAIModelMatch.Vendor.openAI),
            ("groq-openai/gpt-oss-20b", .openAI),
            ("xai-grok-4.5", .xAI),
            ("anthropic-claude-sonnet-5", .anthropic),
            ("google-gemini-3.8-flash", .google),
            ("gateway-zai/glm-5.2", .zhipu)
        ] as [(String, RaycastAIModelMatch.Vendor)])
    func raycastModelIDsNameTheirVendor(_ id: String, _ vendor: RaycastAIModelMatch.Vendor) {
        #expect(RaycastAIModelMatch.vendor(ofRaycastModel: id) == vendor)
    }

    @Test(
        arguments: [
            ("o3", RaycastAIModelMatch.Vendor.openAI),
            ("claude-haiku-4-5", .anthropic),
            ("google/gemini-2.5-flash", .google),
            ("deepseek/deepseek-chat", .deepSeek)
        ] as [(String, RaycastAIModelMatch.Vendor)])
    func routeModelIDsNameTheirVendor(_ id: String, _ vendor: RaycastAIModelMatch.Vendor) {
        #expect(RaycastAIModelMatch.vendor(ofModel: id) == vendor)
    }

    @Test func anUnknownRouteModelNamesNoVendor() {
        #expect(RaycastAIModelMatch.vendor(ofModel: "solar-pro") == nil)
    }

    @Test(
        arguments: [
            ("Unsupported value: 'temperature' does not support 0 with this model.", true),
            ("Invalid value for temperature", true),
            ("Invalid API key", false),
            ("Rate limit reached", false)
        ] as [(String, Bool)])
    func onlyTheRefusalOfATemperatureIsRetriedBare(_ message: String, _ rejects: Bool) {
        #expect(RaycastAIModelMatch.rejectsTemperature(message) == rejects)
    }

    // MARK: - Creativity reaches each body

    private static func configuration(_ provider: AIProviderKind, _ url: String) -> AIHTTPConfiguration {
        AIHTTPConfiguration(provider: provider, baseURL: URL(string: url)!, model: "m")
    }

    @Test func creativityRidesEachRequestShapeOnItsOwnScale() {
        let turn = AIRequest(messages: [AIMessage(role: .user, text: "hi")], temperature: 1.5)
        let compatible = AIRequestBody.make(
            turn, configuration: Self.configuration(.openAI, "https://example.com/v1"))
        #expect(compatible["temperature"] as? Double == 1.5)
        let responses = AIRequestBody.make(
            turn, configuration: Self.configuration(.openAI, "https://api.openai.com/v1"))
        #expect(responses["temperature"] as? Double == 1.5)
        let anthropic = AIRequestBody.make(
            turn, configuration: Self.configuration(.anthropic, "https://api.anthropic.com"))
        #expect(anthropic["temperature"] as? Double == 0.75)
        let plain = AIRequest(messages: [AIMessage(role: .user, text: "hi")])
        #expect(
            AIRequestBody.make(plain, configuration: Self.configuration(.openAI, "https://example.com/v1"))[
                "temperature"] == nil)
        #expect(
            plain.continuing(with: [], tools: []).temperature == nil
                && turn.continuing(with: [], tools: []).temperature == 1.5)
    }

    @Test func outOfRangeCreativityIsClampedRatherThanSent() {
        let high = AIRequest(messages: [AIMessage(role: .user, text: "hi")], temperature: 7)
        let low = AIRequest(messages: [AIMessage(role: .user, text: "hi")], temperature: -2)
        let compatibleHigh = AIRequestBody.make(
            high, configuration: Self.configuration(.openAI, "https://example.com/v1"))
        let anthropicHigh = AIRequestBody.make(
            high, configuration: Self.configuration(.anthropic, "https://api.anthropic.com"))
        let compatibleLow = AIRequestBody.make(
            low, configuration: Self.configuration(.openAI, "https://example.com/v1"))
        #expect(compatibleHigh["temperature"] as? Double == 2)
        #expect(anthropicHigh["temperature"] as? Double == 1)
        #expect(compatibleLow["temperature"] as? Double == 0)
    }

    // MARK: - Extension gate

    @MainActor
    private func makeGate(
        provider: ScriptedAIProvider, consent: Bool? = true,
        ask: (@MainActor (String) async -> Bool?)? = nil
    ) throws -> ExtensionAIGate {
        let suite = "larchcast.extension-ai.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let aiSettings = AISettingsStore(defaults: defaults)
        let connection = AIConnection(
            id: UUID(), name: "test", provider: .openAI, baseURL: "https://example.com/v1",
            models: ["gpt-4o-mini"])
        aiSettings.save(connection)
        aiSettings.select(.api(connection: connection.id, model: "gpt-4o-mini", effort: nil))
        let extensionDefaults = try #require(UserDefaults(suiteName: suite + ".extensions"))
        extensionDefaults.removePersistentDomain(forName: suite + ".extensions")
        let gate = ExtensionAIGate(
            defaults: extensionDefaults, aiSettings: aiSettings, aiEnabled: { true },
            ask: ask ?? { _ in consent },
            makeProvider: { _ in provider })
        gate.settings.isEnabled = true
        return gate
    }

    @MainActor
    @Test func aiAskStreamsChunksAsProgressAndResolvesTheWholeText() async throws {
        let provider = ScriptedAIProvider { _, _ in
            .events([.text("Hel"), .text("lo"), .finished])
        }
        let gate = try makeGate(provider: provider)
        let chunks = Mutex<[String]>([])
        let text = try await gate.ask(
            arguments: [
                .object([
                    "prompt": .string("Say hello"),
                    "creativity": .number(0.5),
                    "model": .string("openai-gpt-4o-mini")
                ])
            ],
            extensionName: "fixture", actingForUser: true,
            progress: { chunk in chunks.withLock { $0.append(chunk) } })
        #expect(text == "Hello")
        #expect(chunks.withLock { $0 } == ["\"Hel\"", "\"lo\""])
        let requests = provider.requests.withLock { $0 }
        #expect(requests.count == 1)
        #expect(requests.first?.messages.first?.text == "Say hello")
        #expect(requests.first?.temperature == 0.5)
    }

    @MainActor
    @Test func aModelThatRefusesTemperatureIsRetriedOnceWithoutIt() async throws {
        let provider = ScriptedAIProvider { _, index in
            if index == 0 {
                return .failure(
                    AIProviderError.responseFailed(
                        "Unsupported value: 'temperature' does not support 0 with this model."))
            }
            return .events([.text("ok"), .finished])
        }
        let gate = try makeGate(provider: provider)
        let text = try await gate.ask(
            arguments: [.object(["prompt": .string("hi"), "creativity": .number(1)])],
            extensionName: "fixture", actingForUser: true, progress: { _ in })
        #expect(text == "ok")
        let temperatures = provider.requests.withLock { $0.map(\.temperature) }
        #expect(temperatures == [1.0, nil])
    }

    @MainActor
    @Test func anUnavailableModelOrDisabledAIFailsWithoutCallingAProvider() async throws {
        let unused = ScriptedAIProvider { _, _ in .events([.finished]) }
        let gate = try makeGate(provider: unused)
        gate.settings.isEnabled = false
        let message = await #expect(throws: ExtensionAIRefusal.self) {
            _ = try await gate.ask(
                arguments: [.object(["prompt": .string("hi")])], extensionName: "fixture",
                actingForUser: true, progress: { _ in })
        }?.localizedDescription
        #expect(message == ExtensionAIRefusal.featureOff.localizedDescription)
        #expect(unused.requests.withLock { $0 }.isEmpty)
    }

    @MainActor
    @Test func providerRefusalFailsTheExtensionCall() async throws {
        let provider = ScriptedAIProvider { _, _ in
            .events([.refusal("Cannot help"), .finished])
        }
        let gate = try makeGate(provider: provider)
        let error = await #expect(throws: AIProviderError.self) {
            _ = try await gate.ask(
                arguments: [.object(["prompt": .string("hi")])], extensionName: "fixture",
                actingForUser: true, progress: { _ in })
        }
        #expect(error == .responseFailed("Cannot help"))
    }

    @MainActor
    @Test func failedProviderCallsDoNotSpendTheRateLimit() async throws {
        let provider = ScriptedAIProvider { _, _ in
            .failure(AIProviderError.responseFailed("network down"))
        }
        let gate = try makeGate(provider: provider)
        for _ in 0..<11 {
            await #expect(throws: (any Error).self) {
                _ = try await gate.ask(
                    arguments: [.object(["prompt": .string("hi")])], extensionName: "fixture",
                    actingForUser: true, progress: { _ in })
            }
        }
        #expect(provider.requests.withLock { $0 }.count == 11)
    }

    @MainActor
    @Test func settingsGrantIsNotOverwrittenByALateConsentAnswer() async throws {
        let provider = ScriptedAIProvider { _, _ in .events([.text("ok"), .finished]) }
        let gateBox = Mutex<ExtensionAIGate?>(nil)
        let started = Mutex(false)
        let gate = try makeGate(provider: provider) { _ in
            started.withLock { $0 = true }
            while gateBox.withLock({ $0?.settings.grants["fixture"] }) == nil {
                await Task.yield()
            }
            return true
        }
        gateBox.withLock { $0 = gate }
        let task = Task {
            try await gate.ask(
                arguments: [.object(["prompt": .string("hi")])], extensionName: "fixture",
                actingForUser: true, progress: { _ in })
        }
        while !started.withLock({ $0 }) { await Task.yield() }
        gate.settings.setGrant(false, for: "fixture")
        await #expect(throws: ExtensionAIRefusal.self) {
            _ = try await task.value
        }
        #expect(gate.settings.grants["fixture"] == false)
        #expect(provider.requests.withLock { $0 }.isEmpty)
    }

    @MainActor
    @Test func cancellingOneWaiterKeepsTheSharedConsentQuestion() async throws {
        let provider = ScriptedAIProvider { _, _ in .events([.text("ok"), .finished]) }
        let asks = Mutex(0)
        let gate = try makeGate(provider: provider) { _ in
            asks.withLock { $0 += 1 }
            try? await Task.sleep(for: .milliseconds(80))
            return Task.isCancelled ? nil : true
        }
        let args = [RenderValue.object(["prompt": .string("hi")])]
        let first = Task {
            try await gate.ask(
                arguments: args, extensionName: "fixture", actingForUser: true, progress: { _ in })
        }
        let second = Task {
            try await gate.ask(
                arguments: args, extensionName: "fixture", actingForUser: true, progress: { _ in })
        }
        while asks.withLock({ $0 }) == 0 { await Task.yield() }
        try await Task.sleep(for: .milliseconds(20))
        first.cancel()
        let text = try await second.value
        #expect(text == "ok")
        await #expect(throws: CancellationError.self) { try await first.value }
        #expect(asks.withLock { $0 } == 1)
        #expect(provider.requests.withLock { $0 }.count == 1)
    }

    @MainActor
    @Test func consentAndOriginGateTheExtensionAI() async throws {
        let provider = ScriptedAIProvider { _, _ in .events([.text("ok"), .finished]) }
        let gate = try makeGate(provider: provider, consent: false)
        let denied = await #expect(throws: ExtensionAIRefusal.self) {
            _ = try await gate.ask(
                arguments: [.object(["prompt": .string("hi")])], extensionName: "fixture",
                actingForUser: true, progress: { _ in })
        }
        #expect(denied == .denied)
        #expect(gate.settings.grants["fixture"] == false)
        #expect(provider.requests.withLock { $0 }.isEmpty)

        let allowGate = try makeGate(provider: provider, consent: true)
        let unattended = await #expect(throws: ExtensionAIRefusal.self) {
            _ = try await allowGate.ask(
                arguments: [.object(["prompt": .string("hi")])], extensionName: "fixture",
                actingForUser: false, progress: { _ in })
        }
        #expect(unattended == .unattended)
        _ = try await allowGate.ask(
            arguments: [.object(["prompt": .string("hi")])], extensionName: "fixture",
            actingForUser: true, progress: { _ in })
        #expect(allowGate.settings.grants["fixture"] == true)
        #expect(provider.requests.withLock { $0 }.count == 1)
    }

}

private final class ScriptedAIProvider: AIProvider, @unchecked Sendable {
    typealias Handler = @Sendable (AIRequest, Int) -> ScriptedStream
    let requests = Mutex<[AIRequest]>([])
    private let handler: Handler

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    enum ScriptedStream: Sendable {
        case events([AIStreamEvent])
        case failure(any Error)
    }

    func stream(_ request: AIRequest) -> AIProviderStream {
        let index = requests.withLock { requests in
            requests.append(request)
            return requests.count - 1
        }
        switch handler(request, index) {
        case .events(let events):
            return AsyncThrowingStream { continuation in
                for event in events { continuation.yield(event) }
                continuation.finish()
            }
        case .failure(let error):
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: error)
            }
        }
    }
}
