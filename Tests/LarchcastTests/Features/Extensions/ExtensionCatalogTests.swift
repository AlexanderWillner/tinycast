import Foundation
import Testing

@testable import Larchcast

struct ExtensionCatalogTests {
    @Test func failedReplacementLeavesThePreviousInstallIntact() throws {
        let scratch = try ScratchDirectory("extension-install-failure")
        let extensions = scratch.url.appending(path: "extensions", directoryHint: .isDirectory)
        let good = try Self.source(in: scratch.url.appending(path: "good"), title: "Good")
        let installed = try ExtensionCatalog.install(from: good, in: extensions)
        let previous = try String(
            contentsOf: installed.directory.appending(path: "index.js"), encoding: .utf8)

        let broken = try Self.source(in: scratch.url.appending(path: "broken"), title: "Broken")
        let blocked = broken.appending(path: "assets/blocked.txt")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: blocked.path)
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o644], ofItemAtPath: blocked.path)
        }

        #expect(throws: ExtensionCatalog.InstallError.self) {
            try ExtensionCatalog.install(from: broken, in: extensions)
        }

        #expect(
            try String(
                contentsOf: installed.directory.appending(path: "index.js"), encoding: .utf8)
                == previous)
        #expect(try FileManager.default.contentsOfDirectory(atPath: extensions.path) == ["demo"])
    }

    @Test func replacementSwapsEveryFileAndRemovesStaleOnes() throws {
        let scratch = try ScratchDirectory("extension-install-replace")
        let extensions = scratch.url.appending(path: "extensions", directoryHint: .isDirectory)
        let first = try Self.source(
            in: scratch.url.appending(path: "first"), title: "First", code: "old")
        let installed = try ExtensionCatalog.install(from: first, in: extensions)
        let stale = installed.directory.appending(path: "stale.txt")
        try Data("stale".utf8).write(to: stale)

        let second = try Self.source(
            in: scratch.url.appending(path: "second"), title: "Second", code: "new")
        let replaced = try ExtensionCatalog.install(from: second, in: extensions)

        #expect(replaced.manifest.title == "Second")
        #expect(
            try String(
                contentsOf: replaced.directory.appending(path: "index.js"), encoding: .utf8)
                == "new")
        #expect(!FileManager.default.fileExists(atPath: stale.path))
        #expect(try FileManager.default.contentsOfDirectory(atPath: extensions.path) == ["demo"])
    }

    private static func source(
        in directory: URL, title: String, code: String = "code"
    ) throws -> URL {
        let fileManager = FileManager.default
        try fileManager.createDirectory(
            at: directory.appending(path: "assets"), withIntermediateDirectories: true)
        let manifest: [String: Any] = [
            "name": "demo",
            "title": title,
            "author": "tester",
            "commands": [["name": "index", "title": title, "mode": "no-view"]]
        ]
        try JSONSerialization.data(withJSONObject: manifest).write(
            to: directory.appending(path: "package.json"))
        try Data(code.utf8).write(to: directory.appending(path: "index.js"))
        try Data("asset".utf8).write(to: directory.appending(path: "assets/blocked.txt"))
        return directory
    }
}
