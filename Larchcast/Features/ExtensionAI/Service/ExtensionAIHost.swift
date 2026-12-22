import Foundation

/// The seam `ExtensionHostBridge` routes `AI.ask` through; `ExtensionAIGate` is the one host.
@MainActor
protocol ExtensionAIHost: AnyObject {
    /// One user turn, streamed to JS as progress and settled as the whole text.
    func ask(
        arguments: [RenderValue], extensionName: String, actingForUser: Bool,
        progress: @escaping @Sendable (String) -> Void
    ) async throws -> String
    /// Resolved at each launch for `environment.canAccess(AI)`.
    func canAccess(extensionName: String) -> Bool
}
