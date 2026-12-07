import Foundation
import Testing
import UIKit
import zlib
@testable import Troy

struct ThumbnailDecodingTests {
    @Test func largeImageIsShrunk() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = try #require(UIGraphicsImageRenderer(size: CGSize(width: 2_000, height: 1_000), format: format)
            .image { $0.cgContext.setFillColor(UIColor.red.cgColor); $0.fill(CGRect(x: 0, y: 0, width: 2_000, height: 1_000)) }
            .pngData())
        let image = try #require(Thumbnail.decode(png))
        #expect(image.size.width == 1_280)
        #expect(image.size.height == 640)
    }

    // A PNG header announcing 20000 × 20000 pixels: refused from its header, before anything is decoded.
    @Test func hugeDimensionsAreRefused() {
        #expect(Thumbnail.decode(Self.pngHeader(width: 20_000, height: 20_000)) == nil)
    }

    @Test func oversizedDownloadIsRefused() {
        #expect(Thumbnail.decode(Data(count: Thumbnail.maxBytes + 1)) == nil)
    }

    @Test func garbageIsRefused() {
        #expect(Thumbnail.decode(Data("not an image".utf8)) == nil)
    }

    private static func pngHeader(width: UInt32, height: UInt32) -> Data {
        func chunk(_ type: String, _ body: Data) -> Data {
            var out = Data()
            out.append(contentsOf: withUnsafeBytes(of: UInt32(body.count).bigEndian, Array.init))
            let typed = Data(type.utf8) + body
            out.append(typed)
            let crc = typed.withUnsafeBytes { UInt32(crc32(0, $0.bindMemory(to: UInt8.self).baseAddress, uInt(typed.count))) }
            out.append(contentsOf: withUnsafeBytes(of: crc.bigEndian, Array.init))
            return out
        }
        var ihdr = Data()
        ihdr.append(contentsOf: withUnsafeBytes(of: width.bigEndian, Array.init))
        ihdr.append(contentsOf: withUnsafeBytes(of: height.bigEndian, Array.init))
        ihdr.append(contentsOf: [8, 2, 0, 0, 0])  // 8-bit RGB
        return Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + chunk("IHDR", ihdr) + chunk("IDAT", Data([0x78, 0x9C, 0x03, 0x00, 0x00, 0x00, 0x00, 0x01])) + chunk("IEND", Data())
    }
}
