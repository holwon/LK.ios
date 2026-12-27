import CoreText
import UIKit

enum ReaderPageMetrics {
    static var top: CGFloat {
        UIFontMetrics(forTextStyle: .body).scaledValue(for: 44)
    }

    static var bottom: CGFloat {
        UIFontMetrics(forTextStyle: .body).scaledValue(for: 52)
    }

    static func contentInsets(for width: ReaderWidth) -> UIEdgeInsets {
        let horizontal = ReaderLayoutMetrics.horizontalInset(for: width)
        return UIEdgeInsets(top: top, left: horizontal, bottom: bottom, right: horizontal)
    }

    static func layoutSize(for size: CGSize) -> CGSize {
        CGSize(width: max(0, size.width), height: max(0, size.height - top - bottom))
    }
}

final class ReaderPageView: UIView {
    private var page: ReaderPage?
    private var settings = ReaderSettings()
    private var theme: ReaderTheme = .white
    private var imageCache: ImageCache?
    private var loadedImages: [Int: UIImage] = [:]
    private var imageTasks: [Int: Task<Void, Never>] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        backgroundColor = theme.uiBackgroundColor
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        accessibilityHint = "左右轻点翻页，中间轻点显示或隐藏控制栏"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme,
        imageCache: ImageCache?
    ) {
        let needsReload = self.page != page || self.settings != settings
        self.page = page
        self.settings = settings
        self.theme = theme
        self.imageCache = imageCache
        backgroundColor = theme.uiBackgroundColor
        accessibilityLabel = page.text.isEmpty ? "空白页" : page.text
        accessibilityValue = "第 \(page.index + 1) 页"

        if needsReload {
            imageTasks.values.forEach { $0.cancel() }
            imageTasks.removeAll()
            loadedImages.removeAll()
            loadImages()
        }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), let page else {
            return
        }
        theme.uiBackgroundColor.setFill()
        context.fill(bounds)

        let isImageOnly = page.lines.isEmpty && !page.images.isEmpty
        let contentRect = isImageOnly
            ? bounds.inset(
                by: UIEdgeInsets(
                    top: ReaderPageMetrics.top * 0.4,
                    left: 12,
                    bottom: ReaderPageMetrics.bottom * 0.6,
                    right: 12
                )
            )
            : bounds.inset(by: ReaderPageMetrics.contentInsets(for: settings.contentWidth))
        guard contentRect.width > 1, contentRect.height > 1 else {
            return
        }

        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        var y = contentRect.minY + min(page.topOffset, max(0, contentRect.height - baseLineHeight))

        for line in page.lines {
            let attributed = NSMutableAttributedString(
                attributedString: ReaderTypography.attributedString(
                    line.text,
                    font: font,
                    emphasisRanges: line.emphasisRanges
                )
            )
            attributed.addAttribute(
                NSAttributedString.Key(kCTForegroundColorAttributeName as String),
                value: theme.uiTextColor.cgColor,
                range: NSRange(location: 0, length: attributed.length)
            )
            var ctLine = CTLineCreateWithAttributedString(attributed)
            if line.isJustified, let justified = CTLineCreateJustifiedLine(ctLine, 1, Double(contentRect.width)) {
                ctLine = justified
            }
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            var leading: CGFloat = 0
            _ = CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading)
            let lineHeight = line.lineHeight ?? max(baseLineHeight, ascent + descent + leading)
            guard y + lineHeight <= contentRect.maxY + 0.5 else {
                break
            }

            context.saveGState()
            context.textMatrix = .identity
            context.translateBy(x: contentRect.minX, y: y + ascent)
            context.scaleBy(x: 1, y: -1)
            context.textPosition = .zero
            CTLineDraw(ctLine, context)
            context.restoreGState()
            y += lineHeight
        }

        for image in page.images {
            let aspect = image.aspectRatio.isFinite && image.aspectRatio > 0.05
                ? image.aspectRatio
                : 2.0 / 3.0
            let widthLimited = contentRect.width / CGFloat(aspect) <= contentRect.height
            let height = widthLimited ? contentRect.width / CGFloat(aspect) : contentRect.height
            let width = widthLimited ? contentRect.width : contentRect.height * CGFloat(aspect)
            let imageY = isImageOnly ? contentRect.midY - height / 2 : y
            let imageRect = CGRect(
                x: contentRect.midX - width / 2,
                y: imageY,
                width: width,
                height: height
            )
            if let loaded = loadedImages[image.assetID] {
                drawAspectFit(loaded, in: imageRect)
            } else {
                drawPlaceholder(in: imageRect)
            }
            y += height
        }
    }

    private func loadImages() {
        guard let page, !page.images.isEmpty else {
            return
        }
        let cache = imageCache
        for image in page.images {
            let assetID = image.assetID
            let url = normalizedURL(image.sourceURL)
            if let cached = ImageMemoryCache.shared.image(for: url) {
                loadedImages[assetID] = cached
                continue
            }
            imageTasks[assetID] = Task { [weak self] in
                var resolved: UIImage?
                if let cache, let data = try? await cache.data(for: url) {
                    resolved = UIImage(data: data)
                }
                if resolved == nil,
                   let (downloaded, _) = try? await URLSession.shared.data(from: url) {
                    if let cache {
                        try? await cache.store(downloaded, for: url)
                    }
                    resolved = UIImage(data: downloaded)
                }
                guard let loaded = resolved, !Task.isCancelled else {
                    return
                }
                ImageMemoryCache.shared.store(loaded, for: url)
                self?.loadedImages[assetID] = loaded
                self?.setNeedsDisplay()
            }
        }
    }

    private func normalizedURL(_ url: URL) -> URL {
        let string = url.absoluteString.replacingOccurrences(of: "&amp;", with: "&")
        return URL(string: string) ?? url
    }

    private func drawAspectFit(_ image: UIImage, in rect: CGRect) {
        guard image.size.width > 0, image.size.height > 0 else {
            return
        }
        let scale = min(rect.width / image.size.width, rect.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let target = CGRect(
            x: rect.midX - size.width / 2,
            y: rect.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
        image.draw(in: target)
    }

    private func drawPlaceholder(in rect: CGRect) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 8)
        UIColor.secondarySystemFill.setFill()
        path.fill()

        let configuration = UIImage.SymbolConfiguration(textStyle: .title2)
        guard let icon = UIImage(systemName: "photo", withConfiguration: configuration)?
            .withTintColor(.secondaryLabel, renderingMode: .alwaysOriginal) else {
            return
        }
        let size = icon.size
        icon.draw(
            in: CGRect(
                x: rect.midX - size.width / 2,
                y: rect.midY - size.height / 2,
                width: size.width,
                height: size.height
            )
        )
    }
}

extension ReaderTheme {
    var uiBackgroundColor: UIColor {
        switch self {
        case .white:
            .white
        case .paper:
            UIColor(red: 0.96, green: 0.93, blue: 0.86, alpha: 1)
        case .gray:
            UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1)
        case .dark:
            UIColor(red: 0.09, green: 0.09, blue: 0.10, alpha: 1)
        }
    }

    var uiTextColor: UIColor {
        switch self {
        case .white, .gray:
            UIColor(red: 0.12, green: 0.12, blue: 0.13, alpha: 1)
        case .paper:
            UIColor(red: 0.20, green: 0.16, blue: 0.10, alpha: 1)
        case .dark:
            UIColor(white: 0.90, alpha: 1)
        }
    }
}
