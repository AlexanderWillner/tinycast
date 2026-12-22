import AppKit
import Foundation
import Testing

@testable import Larchcast

/// Serialized because `ExtensionIconCache`'s own cache is shared by the suite's files.
@MainActor
@Suite(.serialized)
struct ExtensionIconCacheTests {
    @Test func nonSquareArtworkKeepsItsAspectRatio() async throws {
        let scratch = try ScratchDirectory("extension-icon-aspect")
        let fixtures: [(String, Data, CGFloat)] = [
            ("eye.svg", Self.svgData(width: 27.0508, height: 16.748), 27.0508 / 16.748),
            ("mappin.svg", Self.svgData(width: 7.69531, height: 21.4551), 7.69531 / 21.4551),
            ("wide.png", try Self.pngData(width: 512, height: 256), 2),
            ("tall.png", try Self.pngData(width: 256, height: 512), 0.5)
        ]
        for (name, data, aspect) in fixtures {
            let url = scratch.url.appending(path: name)
            try data.write(to: url)
            let image = try #require(await ExtensionIconCache.loadAsync(atPath: url.path))
            let ink = try #require(Self.inkBounds(image))
            let drawn = ink.width / ink.height
            #expect(
                abs(drawn - aspect) / aspect < 0.08,
                "\(name) keeps its \(aspect) aspect ratio: drew \(drawn)")
        }
    }

    @Test func paddedWideArtworkKeepsItsDrawnSizeAndAspect() async throws {
        let scratch = try ScratchDirectory("extension-icon-padding")
        let tight = scratch.url.appending(path: "tight.png")
        let padded = scratch.url.appending(path: "padded.png")
        try Self.pngData(width: 100, height: 50).write(to: tight)
        try Self.pngData(width: 200, height: 200, ink: NSRect(x: 50, y: 75, width: 100, height: 50))
            .write(to: padded)
        let tightImage = try #require(await ExtensionIconCache.loadAsync(atPath: tight.path))
        let paddedImage = try #require(await ExtensionIconCache.loadAsync(atPath: padded.path))
        let tightBounds = try #require(Self.inkBounds(tightImage))
        let paddedBounds = try #require(Self.inkBounds(paddedImage))
        let aspect = tightBounds.width / tightBounds.height
        #expect(abs(aspect - 2) < 0.1, "drew \(tightBounds)")
        #expect(abs(tightBounds.width - paddedBounds.width) <= 1, "\(tightBounds) vs \(paddedBounds)")
        #expect(abs(tightBounds.height - paddedBounds.height) <= 1, "\(tightBounds) vs \(paddedBounds)")
    }

    @Test func changedArtworkAtTheSamePathIsReloaded() async throws {
        let scratch = try ScratchDirectory("extension-icon-reload")
        let url = scratch.url.appending(path: "icon.png")
        let stamp = Date(timeIntervalSince1970: 1_700_000_000)
        let wideData = try Self.pngData(width: 512, height: 128)
        let tallData = try Self.pngData(width: 64, height: 256)
        try wideData.write(to: url)
        try FileManager.default.setAttributes([.modificationDate: stamp], ofItemAtPath: url.path)
        let wide = try #require(await ExtensionIconCache.loadAsync(atPath: url.path))
        let wideInk = try #require(Self.inkBounds(wide))
        #expect(abs(wideInk.width / wideInk.height - 4) < 0.4, "\(wideInk)")

        try tallData.write(to: url)
        try FileManager.default.setAttributes([.modificationDate: stamp], ofItemAtPath: url.path)
        let tall = try #require(await ExtensionIconCache.loadAsync(atPath: url.path))
        let tallInk = try #require(Self.inkBounds(tall))
        #expect(abs(tallInk.width / tallInk.height - 0.25) < 0.05, "\(tallInk)")
    }

    private static func svgData(width: Double, height: Double) -> Data {
        Data(
            """
            <svg xmlns="http://www.w3.org/2000/svg" width="\(width)" height="\(height)">\
            <rect width="\(width)" height="\(height)" fill="#000"/></svg>
            """.utf8)
    }

    private static func pngData(width: Int, height: Int, ink: NSRect? = nil) throws -> Data {
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0))
        let context = try #require(NSGraphicsContext(bitmapImageRep: rep))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        NSColor.red.setFill()
        (ink ?? NSRect(x: 0, y: 0, width: width, height: height)).fill()
        NSGraphicsContext.restoreGraphicsState()
        return try #require(rep.representation(using: .png, properties: [:]))
    }

    /// The alpha bounding box, in pixels of the 96px fitted canvas.
    private static func inkBounds(_ image: NSImage) -> CGSize? {
        guard let rep = image.representations.compactMap({ $0 as? NSBitmapImageRep }).first,
            let data = rep.bitmapData
        else { return nil }
        let width = rep.pixelsWide
        let height = rep.pixelsHigh
        var minX = width, maxX = -1, minY = height, maxY = -1
        for y in 0..<height {
            let row = data.advanced(by: y * rep.bytesPerRow)
            for x in 0..<width {
                guard row[x * 4 + 3] >= 16 else { continue }
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return nil }
        return CGSize(width: maxX - minX + 1, height: maxY - minY + 1)
    }
}
