import Foundation
import Synchronization

/// Every `AI.ask` an extension makes: the gates, its one question, the route and the limit.
@MainActor
final class ExtensionAIGate: ExtensionAIHost {
    private(set) lazy var settings = ExtensionAISettingsStore(defaults: defaults)
    private let defaults: UserDefaults
    private let aiSettings: AISettingsStore
    private let aiEnabled: @MainActor () -> Bool
    /// The button the user chose, or nil when the question was dismissed or could not be shown.
    private let ask: @MainActor (_ extensionName: String) async -> Bool?
    private let makeProvider: @MainActor (AIModelSelection) throws -> any AIProvider
    private var rateLimit = ExtensionAIRateLimit()
    private final class PendingQuestion: Sendable {
        let task: Task<Bool?, Never>
        private let waiters = Mutex<Set<UUID>>([])

        init(task: Task<Bool?, Never>) {
            self.task = task
        }

        func add(_ waiter: UUID) {
            waiters.withLock { _ = $0.insert(waiter) }
        }

        func remove(_ waiter: UUID, cancelIfEmpty: Bool) {
            let shouldCancel = waiters.withLock { waiters in
                waiters.remove(waiter)
                return cancelIfEmpty && waiters.isEmpty
            }
            if shouldCancel { task.cancel() }
        }
    }

    /// One question per extension, however many of its asks arrive while it is up.
    private var questions: [String: PendingQuestion] = [:]

    init(
        defaults: UserDefaults = .standard, aiSettings: AISettingsStore,
        aiEnabled: @escaping @MainActor () -> Bool,
        ask: @escaping @MainActor (_ extensionName: String) async -> Bool?,
        makeProvider: @escaping @MainActor (AIModelSelection) throws -> any AIProvider
    ) {
        self.defaults = defaults
        self.aiSettings = aiSettings
        self.aiEnabled = aiEnabled
        self.ask = ask
        self.makeProvider = makeProvider
    }

    // MARK: - ExtensionAIHost

    func ask(
        arguments: [RenderValue], extensionName name: String, actingForUser: Bool,
        progress: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        let options = arguments.first?.objectValue ?? [:]
        let prompt = try ExtensionAIPolicy.prompt(from: options["prompt"]?.stringValue ?? "")
        let gate = access(name, actingForUser: actingForUser)
        if case .refused(let refusal) = gate { throw refusal }
        guard selection() != nil else { throw ExtensionAIRefusal.noModel }
        if gate == .ask {
            switch await answer(for: name) {
            case true?: break
            case false?: throw ExtensionAIRefusal.denied
            case nil: throw ExtensionAIRefusal.unanswered
            }
            try Task.checkCancellation()
            if case .refused(let refusal) = access(name, actingForUser: actingForUser) { throw refusal }
        }
        guard let fallback = selection() else { throw ExtensionAIRefusal.noModel }
        let (route, provider) = try route(for: options["model"]?.stringValue, fallback: fallback)
        let admittedAt = Date()
        if let wait = rateLimit.admit(name, at: admittedAt) {
            throw ExtensionAIRefusal.rateLimited(seconds: max(1, Int(wait.rounded(.up))))
        }
        let temperature = ExtensionAIPolicy.temperature(
            creativity: options["creativity"],
            brand: ExtensionAIModelRoute.brand(of: route, among: aiSettings.connections))
        var request = ExtensionAIPolicy.request(prompt: prompt, temperature: temperature)
        var answered = false
        while true {
            do {
                var text = ""
                for try await event in provider.stream(request) {
                    try Task.checkCancellation()
                    switch event {
                    case .text(let delta):
                        guard !delta.isEmpty else { continue }
                        answered = true
                        text += delta
                        progress(ExtensionRuntime.jsonString(from: delta))
                    case .refusal(let message):
                        throw AIProviderError.responseFailed(message)
                    default:
                        continue
                    }
                }
                try Task.checkCancellation()
                return text
            } catch {
                if !answered, !Task.isCancelled,
                    let retry = ExtensionAIPolicy.withoutTemperature(request, after: error)
                {
                    request = retry
                    continue
                }
                if !answered { rateLimit.refund(name, at: admittedAt) }
                throw error
            }
        }
    }

    /// Runs at every launch, so it only reads: a dangling pick is repaired by the Settings section.
    func canAccess(extensionName: String) -> Bool {
        if case .refused = access(extensionName, actingForUser: true) { return false }
        return selection() != nil
    }

    // MARK: - Settings

    func setEnabled(_ enabled: Bool) {
        settings.isEnabled = enabled
    }

    /// The pick for extensions unless its connection or model was deleted, else AI Chat's default.
    func selection() -> AIModelSelection? {
        let chosen = settings.model.flatMap {
            ExtensionAIPolicy.isDangling($0, connections: aiSettings.connections) ? nil : $0
        }
        return chosen ?? aiSettings.defaultModel
    }

    // MARK: - Asking

    private func route(
        for requested: String?, fallback: AIModelSelection
    ) throws -> (AIModelSelection, any AIProvider) {
        if settings.honorsModels, let requested,
            let mapped = ExtensionAIModelRoute.selection(
                for: requested, fallback: fallback, offered: offeredConnections()),
            let provider = try? makeProvider(mapped)
        {
            return (mapped, provider)
        }
        return (fallback, try makeProvider(fallback))
    }

    /// Enabled API connections with only the models their pickers show.
    private func offeredConnections() -> [AIConnection] {
        aiSettings.connections.compactMap { connection in
            let source = AIModelSource.api(connection.id)
            guard aiSettings.isRouteEnabled(source) else { return nil }
            var offered = connection
            offered.models = connection.models.filter { aiSettings.isModelShown($0, in: source) }
            return offered
        }
    }

    private func access(_ name: String, actingForUser: Bool) -> ExtensionAIAccess {
        ExtensionAIPolicy.access(
            featureOn: settings.isEnabled, aiOn: aiEnabled(), actingForUser: actingForUser,
            grant: settings.grants[name])
    }

    /// Only a chosen button is kept: a question dismissed or never shown asks again next time.
    private func answer(for name: String) async -> Bool? {
        let question: PendingQuestion
        if let pending = questions[name] {
            question = pending
        } else {
            let asking = Task<Bool?, Never> { [weak self] in
                defer { self?.questions[name] = nil }
                guard let self else { return nil }
                let answer = await self.ask(name)
                if let answer, self.settings.grants[name] == nil {
                    self.settings.setGrant(answer, for: name)
                }
                return answer
            }
            question = PendingQuestion(task: asking)
            questions[name] = question
        }
        let waiter = UUID()
        question.add(waiter)
        defer { question.remove(waiter, cancelIfEmpty: false) }
        return await withTaskCancellationHandler {
            await question.task.value
        } onCancel: {
            question.remove(waiter, cancelIfEmpty: true)
        }
    }
}
