import Testing

@testable import Larchcast

struct ExtensionSearchStateTests {
    @Test func uncontrolledScreenLeavesTheFieldAlone() {
        var search = ExtensionSearchState()
        #expect(search.searchTextRendered(nil, hasSearchHandler: true, query: "typed") == nil)
    }

    @Test func prefilledSearchTextReachesTheFieldAndLaterEchoIsAbsorbed() {
        var search = ExtensionSearchState()
        #expect(search.searchTextRendered("", hasSearchHandler: true, query: "") == nil)
        #expect(search.searchTextRendered("Runde", hasSearchHandler: true, query: "") == "Runde")
        search.queryChanged(to: "Runde")
        #expect(search.searchTextRendered("Runde", hasSearchHandler: true, query: "Runde") == nil)
    }

    @Test func launchTypedTextIsKeptForTheMountingHandler() {
        var search = ExtensionSearchState()
        #expect(search.searchTextRendered("", hasSearchHandler: true, query: "fallback") == nil)

        search = ExtensionSearchState()
        #expect(search.searchTextRendered("seed", hasSearchHandler: true, query: "") == "seed")
    }

    @Test func lateEchoesNeverSwallowNewerKeystrokesOrAnActionValue() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        for typed in ["a", "ab", "abc"] { search.queryChanged(to: typed) }
        #expect(search.searchTextRendered("a", hasSearchHandler: true, query: "abc") == nil)
        #expect(search.searchTextRendered("ab", hasSearchHandler: true, query: "abc") == nil)
        #expect(search.searchTextRendered("abc", hasSearchHandler: true, query: "abc") == nil)
        #expect(
            search.searchTextRendered("Leffe Blonde", hasSearchHandler: true, query: "abc")
                == "Leffe Blonde")
    }

    @Test func throttledEchoAbsorbsSkippedKeystrokes() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        for typed in ["h", "he", "hel"] { search.queryChanged(to: typed) }
        #expect(search.searchTextRendered("hel", hasSearchHandler: true, query: "hel") == nil)
        #expect(search.searchTextRendered("he", hasSearchHandler: true, query: "hel") == "he")
    }

    @Test func valueSetMidTypingReachesTheFieldWithoutBeingForwarded() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        search.queryChanged(to: "h")
        #expect(search.searchTextRendered("Runde", hasSearchHandler: true, query: "h") == "Runde")
        search.queryChanged(to: "Runde")
        #expect(!search.forwardsSearchText("Runde"))
        #expect(!search.forwardsSearchText("Runde"))
        #expect(search.searchTextRendered("h", hasSearchHandler: true, query: "Runde") == "h")
        search.queryChanged(to: "h")
        search.queryChanged(to: "hi")
        #expect(search.forwardsSearchText("hi"))
        search.queryChanged(to: "Runde")
        #expect(search.forwardsSearchText("Runde"))
    }

    @Test func clearAndPresetValuesReachTheFieldRepeatedly() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("abc", hasSearchHandler: true, query: "abc")
        for preset in ["", "foo", ""] {
            #expect(search.searchTextRendered(preset, hasSearchHandler: true, query: "x") == preset)
            search.queryChanged(to: preset)
        }
    }

    @Test func aKeystrokeNotYetRecordedWinsOverRenderedText() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        _ = search.searchTextRendered("X", hasSearchHandler: true, query: "")
        #expect(search.searchTextRendered("Y", hasSearchHandler: true, query: "Z") == nil)
        search.queryChanged(to: "Z")
        #expect(search.forwardsSearchText("Z"))
        #expect(search.searchTextRendered("Z", hasSearchHandler: true, query: "Z") == nil)
    }

    @Test func lineBreaksFoldAndAClearedValueIsNotRefilledWithoutAnAction() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        #expect(search.searchTextRendered("Runde\n", hasSearchHandler: true, query: "") == "Runde")
        search.queryChanged(to: "Runde")
        #expect(!search.forwardsSearchText("Runde"))
        #expect(search.searchTextRendered("Runde\n", hasSearchHandler: true, query: "Runde") == nil)

        search = ExtensionSearchState()
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        _ = search.searchTextRendered("Runde", hasSearchHandler: true, query: "")
        search.queryChanged(to: "Runde")
        search.queryChanged(to: "")
        #expect(search.forwardsSearchText(""))
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        #expect(search.searchTextRendered("Runde\n", hasSearchHandler: true, query: "") == nil)
        search.queryChanged(to: "W")
        _ = search.searchTextRendered("W", hasSearchHandler: true, query: "W")
        #expect(search.searchTextRendered("Runde", hasSearchHandler: true, query: "W") == "Runde")
    }

    @Test func anActionAndAnExtensionClearReachTheFieldAgain() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        _ = search.searchTextRendered("foo", hasSearchHandler: true, query: "")
        search.queryChanged(to: "foo")
        search.queryChanged(to: "")
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        search.actionDispatched()
        #expect(search.searchTextRendered("foo", hasSearchHandler: true, query: "") == "foo")
        search.queryChanged(to: "foo")
        search.extensionClearsSearchBar()
        search.queryChanged(to: "")
        #expect(search.searchTextRendered("", hasSearchHandler: true, query: "") == nil)
        #expect(search.searchTextRendered("foo", hasSearchHandler: true, query: "") == "foo")
    }

    @Test func pushedScreensKeepTheirOwnControlledTextAndReturnSafely() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("parent", hasSearchHandler: true, query: "parent")
        _ = search.navigate(to: 2, current: .init(query: "parent", selection: 0))
        #expect(search.searchTextRendered("parent", hasSearchHandler: true, query: "") == "parent")
        _ = search.navigate(to: 1, current: .init(query: "parent", selection: 0))
        #expect(search.searchTextRendered("parent", hasSearchHandler: true, query: "parent") == nil)

        search = ExtensionSearchState()
        _ = search.searchTextRendered(nil, hasSearchHandler: true, query: "x")
        _ = search.navigate(to: 2, current: .init(query: "x", selection: 0))
        _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        search.queryChanged(to: "")
        _ = search.searchTextRendered("foo", hasSearchHandler: true, query: "")
        search.queryChanged(to: "foo")
        #expect(search.searchTextRendered("", hasSearchHandler: true, query: "foo") == "")
    }

    @Test func aScreenThatNeverEchoesForgetsItsOldestKeystrokes() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("fixed", hasSearchHandler: true, query: "fixed")
        for count in 1...40 { search.queryChanged(to: String(repeating: "k", count: count)) }
        #expect(search.searchTextRendered("k", hasSearchHandler: true, query: "kkkk") == "k")
    }

    @Test func withoutAHandlerChangedTextAlwaysApplies() {
        var search = ExtensionSearchState()
        _ = search.searchTextRendered("seed", hasSearchHandler: false, query: "seed")
        search.queryChanged(to: "typed")
        #expect(search.searchTextRendered("typed", hasSearchHandler: false, query: "other") == "typed")
    }

    /// The field and a command trading texts in order, as the runtime's serial queue delivers them.
    struct SearchRoundTrip {
        enum Step {
            case type(String)
            case set(String)
            case deliver
        }

        var search = ExtensionSearchState()
        var field = ""
        var command = ""
        var inFlight: [String] = []
        let reply: (String) -> String

        init(reply: @escaping (String) -> String = { $0 }) {
            self.reply = reply
            _ = search.searchTextRendered("", hasSearchHandler: true, query: "")
        }

        mutating func edit(_ text: String) {
            field = text
            search.queryChanged(to: text)
            if search.forwardsSearchText(text) { inFlight.append(text) }
        }

        mutating func render(_ text: String, replyTo: String? = nil) {
            command = text
            if let shown = search.searchTextRendered(
                text, hasSearchHandler: true, query: field, replyTo: replyTo)
            {
                edit(shown)
            }
        }

        mutating func deliverNext() {
            guard !inFlight.isEmpty else { return }
            let input = inFlight.removeFirst()
            render(reply(input), replyTo: input)
        }

        mutating func settles(_ steps: [Step]) -> Bool {
            for step in steps {
                switch step {
                case .type(let text): edit(text)
                case .set(let text): render(text)
                case .deliver where !inFlight.isEmpty: deliverNext()
                case .deliver: break
                }
            }
            for _ in 0..<40 where !inFlight.isEmpty { deliverNext() }
            return inFlight.isEmpty && field == command
        }
    }

    @Test func anOlderUppercasedReplyDoesNotOverwriteNewerTyping() {
        var upper = SearchRoundTrip { $0.uppercased() }
        upper.edit("a")
        upper.edit("ab")
        upper.deliverNext()
        #expect(upper.field == "ab")
        upper.deliverNext()
        #expect(upper.field == "AB")
    }

    @Test func controlledSearchRoundTripsSettle() {
        var upper = SearchRoundTrip { $0.uppercased() }
        #expect(upper.settles([.type("a"), .type("ab")]) && upper.field == "AB")

        var twice = SearchRoundTrip()
        #expect(
            twice.settles([.type("abc"), .deliver, .set(""), .set("saved")])
                && twice.field == "saved")

        var mid = SearchRoundTrip()
        let midSettled = mid.settles([.type("h"), .set("Runde"), .type("Runde2"), .deliver])
        #expect(midSettled)

        var presets = SearchRoundTrip()
        #expect(
            presets.settles([.type("a"), .deliver, .set(""), .set("foo"), .set("")])
                && presets.field == "")

        var repeated = SearchRoundTrip()
        #expect(
            repeated.settles([.type("x"), .set("y"), .type("x"), .deliver, .deliver])
                && repeated.field == "x")

        var racing = SearchRoundTrip()
        let racingSettled = racing.settles([.type("a"), .type(""), .set(""), .deliver, .deliver])
        #expect(racingSettled)
    }
}
