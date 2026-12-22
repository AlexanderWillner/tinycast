import Foundation
import Testing

@testable import Larchcast

struct ExtensionAITests {
    @Test func accessGatesFollowTheThreeSwitchesAndConsent() {
        #expect(
            ExtensionAIPolicy.access(featureOn: false, aiOn: true, actingForUser: true, grant: true)
                == .refused(.featureOff))
        #expect(
            ExtensionAIPolicy.access(featureOn: true, aiOn: false, actingForUser: true, grant: true)
                == .refused(.aiOff))
        #expect(
            ExtensionAIPolicy.access(featureOn: true, aiOn: true, actingForUser: false, grant: true)
                == .refused(.unattended))
        #expect(
            ExtensionAIPolicy.access(featureOn: true, aiOn: true, actingForUser: true, grant: nil)
                == .ask)
        #expect(
            ExtensionAIPolicy.access(featureOn: true, aiOn: true, actingForUser: true, grant: true)
                == .allowed)
        #expect(
            ExtensionAIPolicy.access(featureOn: true, aiOn: true, actingForUser: true, grant: false)
                == .refused(.denied))
    }

    @Test func promptRejectsBlankAndOversizedText() {
        #expect(throws: ExtensionAIRefusal.emptyPrompt) {
            try ExtensionAIPolicy.prompt(from: " \n\t")
        }
        let oversized = String(repeating: "a", count: ExtensionAIPolicy.maxPromptBytes + 1)
        #expect(throws: ExtensionAIRefusal.self) {
            try ExtensionAIPolicy.prompt(from: oversized)
        }
        let echoed = try? ExtensionAIPolicy.prompt(from: "hello")
        #expect(echoed == "hello")
    }

    @Test func creativityBecomesATemperatureWithinTheScale() {
        #expect(ExtensionAIPolicy.temperature(creativity: .string("low"), brand: .openAI) == 0.4)
        #expect(ExtensionAIPolicy.temperature(creativity: .string("maximum"), brand: .claude) == 1.5)
        #expect(ExtensionAIPolicy.temperature(creativity: .number(7), brand: .openAI) == 2)
        #expect(ExtensionAIPolicy.temperature(creativity: .number(-2), brand: .openAI) == 0)
        #expect(ExtensionAIPolicy.temperature(creativity: .string("high"), brand: .gemini) == nil)
        #expect(ExtensionAIPolicy.temperature(creativity: .string("unknown"), brand: .openAI) == nil)
    }

    @Test func rateLimitAdmitsTenAMinuteAndOneHundredAnHour() {
        var perMinute = ExtensionAIRateLimit()
        let start = Date(timeIntervalSince1970: 1_000_000)
        for _ in 0..<10 {
            #expect(perMinute.admit("fixture", at: start) == nil)
        }
        let wait = perMinute.admit("fixture", at: start.addingTimeInterval(1))
        #expect(wait != nil && wait! > 0)
        #expect(perMinute.admit("other", at: start.addingTimeInterval(1)) == nil)
        #expect(perMinute.admit("fixture", at: start.addingTimeInterval(61)) == nil)

        var perHour = ExtensionAIRateLimit()
        for minute in 0..<10 {
            for _ in 0..<10 {
                #expect(perHour.admit("fixture", at: start.addingTimeInterval(Double(minute) * 61)) == nil)
            }
        }
        #expect(perHour.admit("fixture", at: start.addingTimeInterval(610)) != nil)
    }

    @Test func aRefundedAdmissionDoesNotCount() {
        var limit = ExtensionAIRateLimit()
        let start = Date(timeIntervalSince1970: 1_000_000)
        #expect(limit.admit("fixture", at: start) == nil)
        limit.refund("fixture", at: start)
        for _ in 0..<10 {
            #expect(limit.admit("fixture", at: start) == nil)
        }
        #expect(limit.admit("fixture", at: start.addingTimeInterval(1)) != nil)
    }

    @Test func namedModelsResolveToTheClosestOfferedVendor() {
        let openAI = UUID()
        let anthropic = UUID()
        let router = UUID()
        let connections = [
            AIConnection(
                id: openAI, name: "OpenAI", provider: .openAI, baseURL: "https://api.openai.com/v1",
                models: ["gpt-4o-mini"]),
            AIConnection(
                id: anthropic, name: "Anthropic", provider: .anthropic,
                baseURL: "https://api.anthropic.com", models: ["claude-haiku-4-5"]),
            AIConnection(
                id: router, name: "OpenRouter", provider: .openRouter,
                baseURL: "https://openrouter.ai/api/v1", models: ["anthropic/claude-opus-4-7"]),
        ]
        let picked = ExtensionAIModelRoute.selection(
            for: "Anthropic_Claude_Haiku_4.5",
            fallback: .api(connection: openAI, model: "gpt-4o-mini", effort: nil),
            offered: connections)
        #expect(picked == .api(connection: anthropic, model: "claude-haiku-4-5", effort: nil))
        #expect(
            ExtensionAIModelRoute.selection(
                for: "Groq_OpenAI_GPT_OSS_20B",
                fallback: .api(connection: openAI, model: "gpt-4o-mini", effort: nil),
                offered: connections) == nil)
        #expect(
            ExtensionAIModelRoute.selection(
                for: "OpenAI_GPT_4o",
                fallback: .api(connection: openAI, model: "gpt-4o-mini", effort: nil),
                offered: connections) == nil)
    }

    @MainActor
    @Test func extensionAISettingsPersistAndForgetsGrants() throws {
        let scratch = try ScratchDefaults("extension-ai")
        let store = ExtensionAISettingsStore(defaults: scratch.defaults)
        store.isEnabled = true
        store.honorsModels = true
        let selection = AIModelSelection.api(
            connection: UUID(), model: "gpt-4o-mini", effort: nil)
        store.select(selection)
        store.setGrant(true, for: "one")
        store.setGrant(false, for: "two")
        let reloaded = ExtensionAISettingsStore(defaults: scratch.defaults)
        #expect(reloaded.isEnabled)
        #expect(reloaded.honorsModels)
        #expect(reloaded.model == selection)
        #expect(reloaded.grants == ["one": true, "two": false])
        reloaded.forget(["one"])
        #expect(reloaded.grants == ["two": false])
        reloaded.forgetAll()
        #expect(reloaded.grants.isEmpty)
    }

    @MainActor
    @Test func reloadAdoptsTheOtherProcessesWrites() throws {
        let scratch = try ScratchDefaults("extension-ai-reload")
        let reader = ExtensionAISettingsStore(defaults: scratch.defaults)
        reader.isEnabled = false
        reader.honorsModels = false
        let writer = ExtensionAISettingsStore(defaults: scratch.defaults)
        writer.isEnabled = true
        writer.honorsModels = true
        let selection = AIModelSelection.api(
            connection: UUID(), model: "gpt-4o-mini", effort: nil)
        writer.select(selection)
        writer.setGrant(true, for: "fixture")
        reader.reload()
        #expect(reader.isEnabled)
        #expect(reader.honorsModels)
        #expect(reader.model == selection)
        #expect(reader.grants == ["fixture": true])
    }
}
