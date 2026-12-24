import Foundation

extension AppCore {
    func cleanUpDictation(
        _ transcript: String, level: DictationCleanup,
        onDelta: @MainActor (String) -> Void
    ) async throws -> String {
        guard settings.aiEnabled else {
            throw AIProviderError.unavailable(
                String(localized: "Turn on AI in Settings → AI to clean up dictated text."))
        }
        guard let selection = settings.dictationCleanupModel ?? aiSettings.defaultModel else {
            throw AIProviderError.unavailable(
                String(localized: "Choose a default AI model in Settings."))
        }
        let provider = try AIProviderFactory.make(
            selection: selection, settings: aiSettings, subscription: chatGPTSubscription,
            installedAI: installedAI, guardrails: .permissiveContentTransformations)
        let request = AIRequest(
            instructions: DictationCleanupPrompt.instructions(for: level),
            messages: [
                AIMessage(role: .user, text: DictationCleanupPrompt.message(for: transcript))
            ],
            maxOutputTokens: provider is AppleIntelligenceProvider
                ? max(transcript.count / 3, 64) : AIRequest.defaultMaxOutputTokens)
        var cleaned = ""
        var truncated = false
        for try await event in provider.stream(request) {
            try Task.checkCancellation()
            switch event {
            case .text(let delta):
                cleaned += delta
                onDelta(cleaned)
            case .truncated:
                truncated = true
            default:
                continue
            }
        }
        if truncated {
            throw AIProviderError.responseFailed(
                String(localized: "The cleanup response was cut off."))
        }
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AIProviderError.responseFailed(String(localized: "The model returned nothing."))
        }
        return trimmed
    }
}
