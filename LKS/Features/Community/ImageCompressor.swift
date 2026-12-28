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
    static let avatarPixelSize: CGFloat = 512
    static let avatarCropViewSide: CGFloat = 280

    static func avatarPNGData(
        from image: UIImage,
        size: CGFloat = avatarPixelSize,
        zoom: CGFloat = 1,
        offset: CGSize = .zero,
        viewSide: CGFloat = avatarCropViewSide
    ) -> Data? {
        let width = image.size.width
        let height = image.size.height
        guard width > 0, height > 0 else {
            return nil
        }
        let longest = max(width, height)
        let baseScale = size / longest
        let zoomed = max(zoom, 1)
        let drawnWidth = width * baseScale * zoomed
        let drawnHeight = height * baseScale * zoomed
        let shiftScale = viewSide > 0 ? size / viewSide : 0
        let originX = (size - drawnWidth) / 2 + offset.width * shiftScale
        let originY = (size - drawnHeight) / 2 + offset.height * shiftScale
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        return renderer.pngData { context in
            context.cgContext.setFillColor(UIColor.white.cgColor)
            context.cgContext.fill(CGRect(x: 0, y: 0, width: size, height: size))
            image.draw(in: CGRect(x: originX, y: originY, width: drawnWidth, height: drawnHeight))
        }
    }
}
