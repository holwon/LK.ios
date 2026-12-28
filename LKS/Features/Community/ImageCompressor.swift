import UIKit

enum ImageCompressor {
    static let maxPixelDimension: CGFloat = 1600
    static let defaultJPEGQuality: CGFloat = 0.82

    static func compressedJPEGData(
        from image: UIImage,
        maxDimension: CGFloat = maxPixelDimension,
        quality: CGFloat = defaultJPEGQuality
    ) -> Data? {
        let resized = resizedImage(image, maxPixelDimension: maxDimension)
        return resized.jpegData(compressionQuality: quality)
    }

    static func resizedImage(_ image: UIImage, maxPixelDimension: CGFloat) -> UIImage {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        guard pixelWidth > 0, pixelHeight > 0, maxPixelDimension > 0 else {
            return image
        }
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxPixelDimension else {
            return image
        }
        let ratio = maxPixelDimension / longest
        let targetSize = CGSize(
            width: max(1, (pixelWidth * ratio).rounded()),
            height: max(1, (pixelHeight * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}


extension ImageCompressor {
    static func squareJPEGData(from image: UIImage, size: CGFloat, quality: CGFloat = defaultJPEGQuality) -> Data? {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        guard pixelWidth > 0, pixelHeight > 0 else {
            return nil
        }
        let side = min(pixelWidth, pixelHeight)
        let crop = CGRect(
            x: (pixelWidth - side) / 2,
            y: (pixelHeight - side) / 2,
            width: side,
            height: side
        )
        let cgImage = image.cgImage?.cropping(to: crop)
        let cropped = cgImage.map { UIImage(cgImage: $0, scale: 1, orientation: .up) } ?? image
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
            .image { context in
                cropped.draw(in: CGRect(x: 0, y: 0, width: size, height: size))
            }
        return rendered.jpegData(compressionQuality: quality)
    }
}
