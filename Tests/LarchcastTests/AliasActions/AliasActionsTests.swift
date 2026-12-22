import Foundation
import Testing

@testable import Larchcast

struct AliasActionsTests {
    @Test func aliasDraftCommitsTrimsAndCancels() {
        var draft = InlineAliasDraft(saved: "Old")
        #expect(draft.apply(.text(" Alias")) == .editing)
        #expect(draft.text == "Old Alias")
        #expect(draft.apply(.deleteBackward) == .editing)
        #expect(draft.apply(.commit) == .committed("Old Alia"))
        #expect(draft.apply(.cancel) == .cancelled)

        var blank = InlineAliasDraft(saved: nil)
        #expect(blank.apply(.text("   ")) == .editing)
        #expect(blank.apply(.commit) == .committed(""))
        #expect(InlineAliasDraft.printable("a\u{7F}\u{F700}b") == "ab")
    }
}
