import UIKit
import XCTest
@testable import LKS

final class ImageCompressorTests: XCTestCase {
    func testDownscalesLandscapeImageToMaxLongestSide1600() throws {
        let image = makeImage(width: 3200, height: 1600)

        let data = try XCTUnwrap(ImageCompressor.compressedJPEGData(from: image))

        XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xD8])
        let decoded = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(decoded.width, 1600)
        XCTAssertEqual(decoded.height, 800)
    }

    func testDownscalesPortraitImagePreservingAspectRatio() throws {
        let image = makeImage(width: 1200, height: 3000)

        let data = try XCTUnwrap(ImageCompressor.compressedJPEGData(from: image))

        let decoded = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(decoded.width, 640)
        XCTAssertEqual(decoded.height, 1600)
        XCTAssertLessThanOrEqual(max(decoded.width, decoded.height), 1600)
    }

    func testSmallImageKeepsDimensionsAndEncodesJPEG() throws {
        let image = makeImage(width: 800, height: 600)

        let data = try XCTUnwrap(ImageCompressor.compressedJPEGData(from: image))

        XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xD8])
        let decoded = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(decoded.width, 800)
        XCTAssertEqual(decoded.height, 600)
    }

    func testScaleFactorImageUsesPixelDimensions() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 500), format: format)
        let image = renderer.image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1000, height: 500))
        }
        XCTAssertEqual(image.cgImage?.width, 2000)

        let data = try XCTUnwrap(ImageCompressor.compressedJPEGData(from: image))

        let decoded = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(decoded.width, 1600)
        XCTAssertEqual(decoded.height, 800)
    }

    func testAvatarPNGDataOutputs512SquarePNG() throws {
        let image = makeImage(width: 400, height: 200)

        let data = try XCTUnwrap(ImageCompressor.avatarPNGData(from: image, zoom: 1, offset: .zero))

        XCTAssertEqual(Array(data.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        let decoded = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(decoded.width, 512)
        XCTAssertEqual(decoded.height, 512)

        let zoomed = try XCTUnwrap(ImageCompressor.avatarPNGData(from: image, zoom: 2, offset: .zero))
        XCTAssertNotEqual(data, zoomed)
    }

    private func makeImage(width: Int, height: Int) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        return renderer.image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
}
