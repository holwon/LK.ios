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
    private struct LineLayout {
        let ctLine: CTLine
        let baselineY: CGFloat
        let lineRect: CGRect
        let textRect: CGRect
        let lineHeight: CGFloat
    }

    private var page: ReaderPage?
    private var settings = ReaderSettings()
    private var theme: ReaderTheme = .white
    private var imageCache: ImageCache?
    private var loadedImages: [Int: UIImage] = [:]
    private var imageTasks: [Int: Task<Void, Never>] = [:]
    private var paragraphs: [ReaderParagraphDescriptor] = []
    private var badgeControls: [Int: ParagraphBadgeControl] = [:]
    private var pageTextElement: UIAccessibilityElement?
    var onParagraphComment: ((Int) -> Void)?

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
        imageCache: ImageCache?,
        paragraphs: [ReaderParagraphDescriptor] = []
    ) {
        let needsReload = self.page != page || self.settings != settings
        self.page = page
        self.settings = settings
        self.theme = theme
        self.imageCache = imageCache
        self.paragraphs = paragraphs
        backgroundColor = theme.uiBackgroundColor
        accessibilityLabel = page.text.isEmpty ? "空白页" : page.text
        accessibilityValue = "第 \(page.index + 1) 页"

        if needsReload {
            imageTasks.values.forEach { $0.cancel() }
            imageTasks.removeAll()
            loadedImages.removeAll()
            loadImages()
        }
        updateBadges()
        setNeedsDisplay()
    }

    func update(paragraphs: [ReaderParagraphDescriptor]) {
        self.paragraphs = paragraphs
        updateBadges()
        setNeedsDisplay()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutBadges()
        if !badgeControls.isEmpty {
            pageTextElement?.accessibilityFrameInContainerSpace = bounds
        }
    }

    private func updateBadges() {
        guard let page else {
            removeAllBadges()
            return
        }
        let placements = ParagraphBadgeMapper.placements(for: page, paragraphs: paragraphs)
        let active = Set(placements.map(\.paragraphNo))
        for number in badgeControls.keys where !active.contains(number) {
            badgeControls[number]?.removeFromSuperview()
            badgeControls.removeValue(forKey: number)
        }
        for placement in placements {
            if let control = badgeControls[placement.paragraphNo] {
                control.update(count: placement.count)
            } else {
                let control = ParagraphBadgeControl(
                    paragraphNo: placement.paragraphNo,
                    count: placement.count
                )
                control.addTarget(self, action: #selector(handleBadgeTap(_:)), for: .touchUpInside)
                addSubview(control)
                badgeControls[placement.paragraphNo] = control
            }
        }
        updateAccessibility()
        setNeedsLayout()
    }

    private func removeAllBadges() {
        for control in badgeControls.values {
            control.removeFromSuperview()
        }
        badgeControls.removeAll()
        updateAccessibility()
    }

    private func updateAccessibility() {
        if badgeControls.isEmpty {
            isAccessibilityElement = true
            accessibilityElements = nil
            accessibilityLabel = page?.text.isEmpty == false ? page?.text : "空白页"
            accessibilityValue = "第 \((page?.index ?? 0) + 1) 页"
            return
        }
        isAccessibilityElement = false
        let element = pageTextElement ?? UIAccessibilityElement(accessibilityContainer: self)
        element.accessibilityLabel = page?.text.isEmpty == false ? page?.text : "空白页"
        element.accessibilityValue = "第 \((page?.index ?? 0) + 1) 页"
        element.accessibilityTraits = .staticText
        element.accessibilityFrameInContainerSpace = bounds
        pageTextElement = element
        accessibilityElements = [element] + badgeControls.values.sorted { $0.paragraphNo < $1.paragraphNo }
    }

    private func layoutBadges() {
        guard let page, !badgeControls.isEmpty else {
            return
        }
        let placements = ParagraphBadgeMapper.placements(for: page, paragraphs: paragraphs)
        guard !placements.isEmpty, bounds.width > 1, bounds.height > 1 else {
            return
        }
        let contentRect = pageContentRect(for: page)
        guard contentRect.width > 1, contentRect.height > 1 else {
            return
        }
        let lines = layoutLines(page: page, in: contentRect).lines
        for placement in placements {
            guard let control = badgeControls[placement.paragraphNo],
                  placement.lineIndex < lines.count else {
                continue
            }
            let layout = lines[placement.lineIndex]
            let frames = ParagraphBadgeLayout.frames(
                textRect: layout.textRect,
                lineRect: layout.lineRect,
                visualSize: control.visualSize,
                contentRect: contentRect,
                viewSize: bounds.size
            )
            control.frame = frames.hit
        }
    }

    @objc private func handleBadgeTap(_ sender: ParagraphBadgeControl) {
        onParagraphComment?(sender.paragraphNo)
    }

    private func pageContentRect(for page: ReaderPage) -> CGRect {
        let isImageOnly = page.lines.isEmpty && !page.images.isEmpty
        return isImageOnly
            ? bounds.inset(
                by: UIEdgeInsets(
                    top: ReaderPageMetrics.top * 0.4,
                    left: 12,
                    bottom: ReaderPageMetrics.bottom * 0.6,
                    right: 12
                )
            )
            : bounds.inset(by: ReaderPageMetrics.contentInsets(for: settings.contentWidth))
    }

    private func layoutLines(page: ReaderPage, in contentRect: CGRect) -> (lines: [LineLayout], bottomY: CGFloat) {
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        var y = contentRect.minY + min(page.topOffset, max(0, contentRect.height - baseLineHeight))
        var result: [LineLayout] = []
        result.reserveCapacity(page.lines.count)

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
            let width: CGFloat
            if line.isJustified {
                width = contentRect.width
            } else {
                let typographicWidth = CGFloat(CTLineGetTypographicBounds(ctLine, nil, nil, nil))
                width = min(contentRect.width, max(1, typographicWidth))
            }
            let lineRect = CGRect(
                x: contentRect.minX,
                y: y,
                width: contentRect.width,
                height: lineHeight
            )
            let textRect = CGRect(
                x: contentRect.minX,
                y: y,
                width: width,
                height: max(1, ascent + descent)
            )
            result.append(
                LineLayout(
                    ctLine: ctLine,
                    baselineY: y + ascent,
                    lineRect: lineRect,
                    textRect: textRect,
                    lineHeight: lineHeight
                )
            )
            y += lineHeight
        }
        return (result, y)
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), let page else {
            return
        }
        theme.uiBackgroundColor.setFill()
        context.fill(bounds)

        let contentRect = pageContentRect(for: page)
        guard contentRect.width > 1, contentRect.height > 1 else {
            return
        }
        let layout = layoutLines(page: page, in: contentRect)
        for item in layout.lines {
            context.saveGState()
            context.textMatrix = .identity
            context.translateBy(x: contentRect.minX, y: item.baselineY)
            context.scaleBy(x: 1, y: -1)
            context.textPosition = .zero
            CTLineDraw(item.ctLine, context)
            context.restoreGState()
        }

        var y = layout.bottomY
        let isImageOnly = page.lines.isEmpty && !page.images.isEmpty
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
