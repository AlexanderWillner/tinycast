import Foundation
import Testing

@testable import Larchcast

struct SendToAITests {
    @Test func shortTextQuotesAndLongTextStagesANote() {
        let short = SendToAIPayload.make(
            for: .text("  hello  "), maxNoteBytes: AIAttachmentBudget.maxInlinedTextBytes)
        #expect(short?.kind == .text)
        #expect(short?.draft == "\"hello\" ")
        #expect(short?.notes.isEmpty == true)

        let long = String(repeating: "a", count: SendToAIPayload.maxQuotedLength + 1)
        let staged = SendToAIPayload.make(
            for: .text(long), maxNoteBytes: AIAttachmentBudget.maxInlinedTextBytes)
        #expect(staged?.kind == .text)
        #expect(staged?.draft.isEmpty == true)
        #expect(staged?.notes.first?.name == "Clipboard.txt")
        #expect(staged?.notes.first?.text == long)

        let multiline = SendToAIPayload.make(
            for: .text("one\ntwo"), maxNoteBytes: AIAttachmentBudget.maxInlinedTextBytes)
        #expect(multiline?.draft.isEmpty == true)
        #expect(multiline?.notes.first?.text == "one\ntwo")
        #expect(SendToAIPayload.make(for: .text(" \n "), maxNoteBytes: 100) == nil)
    }

    @Test func coloursQuoteAsCopiedAndAddTheirHexOnlyWhenNeeded() {
        let rgb = SendToAIPayload.make(for: .text("rgb(242, 61, 50)"), maxNoteBytes: 1_000)
        #expect(rgb?.kind == .color)
        #expect(rgb?.draft == "rgb(242, 61, 50) (#F23D32) ")
        let hex = SendToAIPayload.make(for: .text("#f23d32"), maxNoteBytes: 1_000)
        #expect(hex?.draft == "#f23d32 ")
    }

    @Test func filesImagesFoldersAndDictationsBecomeTheirPayloads() throws {
        let scratch = try ScratchDirectory("send-to-ai")
        let file = SendToAIPayload.make(
            for: .file(path: "/tmp/report.pdf", isDirectory: false), maxNoteBytes: 1_000)
        #expect(file?.kind == .file)
        #expect(file?.files == ["/tmp/report.pdf"])
        let folder = SendToAIPayload.make(
            for: .file(path: "/tmp/folder", isDirectory: true), maxNoteBytes: 1_000)
        #expect(folder?.kind == .folder)
        #expect(folder?.draft == "\"/tmp/folder\" ")
        let image = SendToAIPayload.make(for: .image(path: "/tmp/shot.png"), maxNoteBytes: 1_000)
        #expect(image?.kind == .image)
        #expect(image?.files == ["/tmp/shot.png"])
        #expect(SendToAIPayload.make(for: .image(path: ""), maxNoteBytes: 1_000) == nil)
        #expect(
            SendToAISource(
                clip: ClipboardItem(text: "clip", sourceBundleID: nil))
                == .text("clip"))
        let fileItem = ClipboardItem(filePath: scratch.url.path, sourceBundleID: nil)
        #expect(
            SendToAISource(clip: fileItem)
                == .file(path: scratch.url.path, isDirectory: true))

        let dictation = SendToAIPayload.make(
            for: .dictation(text: "the answer", request: "what is it?"), maxNoteBytes: 4_000)
        #expect(dictation?.kind == .dictation)
        #expect(dictation?.notes.first?.name == "Voice question.txt")
        #expect(dictation?.notes.first?.text == "Question: what is it?\n\nAnswer: the answer")
        let ordinary = SendToAIPayload.make(
            for: .dictation(text: "hello", request: nil), maxNoteBytes: 4_000)
        #expect(ordinary?.draft == "\"hello\" ")
    }

    @Test func aNoteIsCutOnACharacterAtTheCapWithAMarker() {
        let text = String(repeating: "é", count: 200)
        let capped = SendToAIPayload.capped(text, to: 100)
        #expect(capped.utf8.count <= 100)
        #expect(capped.hasSuffix(SendToAIPayload.cutMarker))
        #expect(capped.dropLast(SendToAIPayload.cutMarker.count).allSatisfy { $0 == "é" })
        #expect(SendToAIPayload.capped("short", to: 100) == "short")
    }
}
