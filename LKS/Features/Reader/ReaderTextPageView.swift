import SwiftUI
import UIKit

final class ReaderTextPageView: UIView, UITextViewDelegate {
    let textView = UITextView()
    private var page: ReaderPage?
    private var settings = ReaderSettings()
    private var theme: ReaderTheme = .white
    private var pageMetrics = ReaderPageMetrics.legacy
    private var paragraphs: [ReaderParagraphDescriptor] = []
    private var badgeControls: [Int: ParagraphBadgeControl] = [:]
    private var lineUTF16Ranges: [NSRange] = []
    private var hitFlash: ReaderHitFlash?
    private var hitHighlightUTF16Range: NSRange?
    private var speechHighlight: ReadAloudSentence?
    private var annotationHighlights: [(range: NSRange, color: UIColor)] = []
    private var annotationIDs: [UUID] = []
    private var annotationTapAction: ((UUID) -> Void)?
    var onAnnotationTap: ((UUID) -> Void)? {
        get { annotationTapAction }
        set {
            annotationTapAction = newValue
            textView.attributedText = attributedTextWithAnnotations()
        }
    }
    var onParagraphComment: ((Int) -> Void)?
    var onAnnotationSelection: ((NSRange) -> AnnotationSelection?)?
    var onAnnotationAction: ((AnnotationSelection, ReaderAnnotationAction) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        textView.backgroundColor = .clear
        textView.isEditable = false
        textView.isSelectable = true
        textView.isScrollEnabled = false
        textView.textContainer.lineFragmentPadding = 0
        textView.textContainerInset = .zero
        textView.dataDetectorTypes = []
        textView.adjustsFontForContentSizeCategory = false
        textView.textDragInteraction?.isEnabled = true
        textView.delegate = self
        addSubview(textView)
        textView.translatesAutoresizingMaskIntoConstraints = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var renderedAttributedText: NSAttributedString? {
        textView.attributedText
    }

    func configure(
        page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme,
        paragraphs: [ReaderParagraphDescriptor] = [],
        pageMetrics: ReaderPageMetrics = .legacy
    ) {
        let needsReload = self.page != page || self.settings != settings || self.theme != theme
        let metricsChanged = self.pageMetrics != pageMetrics
        self.page = page
        self.settings = settings
        self.theme = theme
        self.pageMetrics = pageMetrics
        self.paragraphs = paragraphs
        backgroundColor = theme.uiBackgroundColor
        textView.textColor = theme.uiTextColor
        if needsReload {
            lineUTF16Ranges = Self.lineUTF16Ranges(for: page)
            hitHighlightUTF16Range = Self.highlightUTF16Range(for: page, flash: hitFlash)
            reloadAttributedText()
            textView.accessibilityLabel = page.text
        }
        if metricsChanged {
            setNeedsLayout()
        }
        updateBadges()
    }

    func applyAnnotationHighlights(_ highlights: [(range: NSRange, color: UIColor)], ids: [UUID]) {
        annotationHighlights = highlights
        annotationIDs = ids
        textView.attributedText = attributedTextWithAnnotations()
    }

    private func attributedTextWithAnnotations() -> NSAttributedString {
        guard let page else {
            return NSAttributedString()
        }
        return Self.attributedText(
            for: page,
            settings: settings,
            theme: theme,
            highlightUTF16Ranges: combinedHighlightRanges(),
            annotationHighlights: annotationHighlights
        )
    }

    func applySpeechHighlight(_ sentence: ReadAloudSentence?) {
        guard speechHighlight != sentence else {
            return
        }
        speechHighlight = sentence
        reloadAttributedText()
    }

    func applyHitFlash(_ flash: ReaderHitFlash?) {
        guard hitFlash != flash else {
            return
        }
        hitFlash = flash
        hitHighlightUTF16Range = page.flatMap { Self.highlightUTF16Range(for: $0, flash: flash) }
        reloadAttributedText()
    }

    private func reloadAttributedText() {
        guard let page else {
            return
        }
        textView.attributedText = attributedTextWithAnnotations()
    }

    private func combinedHighlightRanges() -> [NSRange] {
        var ranges: [NSRange] = []
        if let hitHighlightUTF16Range {
            ranges.append(hitHighlightUTF16Range)
        }
        if let speechHighlight, let page,
           let range = Self.speechHighlightUTF16Range(for: page, sentence: speechHighlight) {
            ranges.append(range)
        }
        return ranges
    }

    static func speechHighlightUTF16Range(for page: ReaderPage, sentence: ReadAloudSentence) -> NSRange? {
        let ranges = lineUTF16Ranges(for: page)
        var start: Int?
        var end: Int?
        for (index, lineRange) in ranges.enumerated() {
            let line = page.lines[index]
            let lower = max(line.anchorRange.lowerBound, sentence.anchorRange.lowerBound)
            let upper = min(line.anchorRange.upperBound, sentence.anchorRange.upperBound)
            guard lower < upper else {
                continue
            }
            let localStart = min(max(lower - line.anchorRange.lowerBound, 0), line.text.unicodeScalars.count)
            let localEnd = min(max(upper - line.anchorRange.lowerBound, 0), line.text.unicodeScalars.count)
            guard let utf16Start = line.text.utf16Offset(fromCodePoint: localStart),
                  let utf16End = line.text.utf16Offset(fromCodePoint: localEnd) else {
                continue
            }
            let absoluteStart = lineRange.location + utf16Start
            let absoluteEnd = lineRange.location + utf16End
            if start == nil {
                start = absoluteStart
            }
            end = absoluteEnd
        }
        guard let start, let end, start < end else {
            return nil
        }
        return NSRange(location: start, length: end - start)
    }

    func update(paragraphs: [ReaderParagraphDescriptor]) {
        self.paragraphs = paragraphs
        updateBadges()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let contentRect = bounds.inset(by: pageMetrics.contentInsets(for: settings.contentWidth))
        textView.frame = CGRect(
            x: contentRect.minX,
            y: contentRect.minY + min(page?.topOffset ?? 0, max(0, contentRect.height - 1)),
            width: contentRect.width,
            height: max(0, contentRect.height - (page?.topOffset ?? 0))
        )
        layoutBadges()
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
        setNeedsLayout()
    }

    private func removeAllBadges() {
        for control in badgeControls.values {
            control.removeFromSuperview()
        }
        badgeControls.removeAll()
    }

    private func layoutBadges() {
        guard let page, !badgeControls.isEmpty else {
            return
        }
        let placements = ParagraphBadgeMapper.placements(for: page, paragraphs: paragraphs)
        guard !placements.isEmpty else {
            return
        }
        textView.layoutManager.ensureLayout(for: textView.textContainer)
        let contentRect = bounds.inset(by: pageMetrics.contentInsets(for: settings.contentWidth))
        let textOrigin = textView.frame.origin
        for placement in placements {
            guard let control = badgeControls[placement.paragraphNo],
                  placement.lineIndex < lineUTF16Ranges.count else {
                continue
            }
            let range = lineUTF16Ranges[placement.lineIndex]
            guard range.length > 0 else {
                continue
            }
            let glyphRange = textView.layoutManager.glyphRange(
                forCharacterRange: range,
                actualCharacterRange: nil
            )
            guard glyphRange.length > 0 else {
                continue
            }
            let lineFragment = textView.layoutManager.lineFragmentRect(
                forGlyphAt: glyphRange.location,
                effectiveRange: nil
            )
            let used = textView.layoutManager.lineFragmentUsedRect(
                forGlyphAt: glyphRange.location,
                effectiveRange: nil
            )
            let baseline = textView.layoutManager.location(forGlyphAt: glyphRange.location)
            let font = Self.font(
                at: range.location,
                in: textView.attributedText,
                fallback: settings
            )
            let ascent = font.ascender
            let descent = -font.descender
            let textRect = CGRect(
                x: textOrigin.x + used.minX,
                y: textOrigin.y + baseline.y - ascent,
                width: max(1, used.width),
                height: max(1, ascent + descent)
            )
            let lineRect = lineFragment.offsetBy(dx: textOrigin.x, dy: textOrigin.y)
            let frames = ParagraphBadgeLayout.frames(
                textRect: textRect,
                lineRect: lineRect,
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

    func textView(
        _ textView: UITextView,
        editMenuForTextIn range: NSRange,
        suggestedActions: [UIMenuElement]
    ) -> UIMenu? {
        var primaryActions: [UIMenuElement] = []
        var secondaryActions: [UIMenuElement] = []
        if let selection = onAnnotationSelection?(range) {
            let note = UIAction(title: "写笔记", image: UIImage(systemName: "square.and.pencil")) { [weak self] _ in
                self?.onAnnotationAction?(selection, .note)
            }
            let dictionary = UIAction(title: "查词典", image: UIImage(systemName: "book")) { [weak self] _ in
                self?.onAnnotationAction?(selection, .dictionary)
            }
            let share = UIAction(title: "分享摘录", image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in
                self?.onAnnotationAction?(selection, .shareExcerpt)
            }
            primaryActions.append(note)
            secondaryActions.append(contentsOf: [dictionary, share])
        }
        if let paragraphNo = paragraphNumber(forSelectedRange: range) {
            let action = UIAction(
                title: "发表段评",
                image: UIImage(systemName: "text.bubble")
            ) { [weak self] _ in
                self?.onParagraphComment?(paragraphNo)
            }
            primaryActions.append(action)
        }
        guard !primaryActions.isEmpty || !secondaryActions.isEmpty else {
            return nil
        }
        var children = primaryActions
        let moreActions = secondaryActions + suggestedActions
        if !moreActions.isEmpty {
            children.append(
                UIMenu(
                    title: "更多",
                    image: UIImage(systemName: "ellipsis.circle"),
                    children: moreActions
                )
            )
        }
        return UIMenu(children: children)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        guard let touch = touches.first, annotationIDs.isEmpty == false else {
            return
        }
        let point = touch.location(in: textView)
        let location = textView.layoutManager.characterIndex(
            for: point,
            in: textView.textContainer,
            fractionOfDistanceBetweenInsertionPoints: nil
        )
        guard location < textView.attributedText.length else {
            return
        }
        for (offset, id) in annotationIDs.enumerated() where offset < annotationHighlights.count {
            let range = annotationHighlights[offset].range
            if range.contains(location) {
                annotationTapAction?(id)
                return
            }
        }
    }

    private func paragraphNumber(forSelectedRange range: NSRange) -> Int? {
        guard let page, range.length > 0 else {
            return nil
        }
        let selectionUpper = range.location + range.length
        let lineNumbers = ParagraphBadgeMapper.lineParagraphNumbers(page: page, paragraphs: paragraphs)
        var matched: Set<Int> = []
        for (index, lineRange) in lineUTF16Ranges.enumerated() {
            let lineUpper = lineRange.location + lineRange.length
            guard range.location < lineUpper, selectionUpper > lineRange.location else {
                continue
            }
            guard index < lineNumbers.count, let number = lineNumbers[index] else {
                return nil
            }
            matched.insert(number)
        }
        guard matched.count == 1, let number = matched.first,
              paragraphs.first(where: { $0.number == number })?.hasHash == true
        else {
            return nil
        }
        return number
    }

    private static func font(
        at location: Int,
        in attributed: NSAttributedString?,
        fallback: ReaderSettings
    ) -> UIFont {
        if let attributed, location < attributed.length,
           let value = attributed.attribute(.font, at: location, effectiveRange: nil),
           let font = value as? UIFont {
            return font
        }
        return UIFont.systemFont(ofSize: CGFloat(fallback.fontSize))
    }

    static func lineUTF16Ranges(for page: ReaderPage) -> [NSRange] {
        var ranges: [NSRange] = []
        ranges.reserveCapacity(page.lines.count)
        var location = 0
        for (index, line) in page.lines.enumerated() {
            let length = (line.text as NSString).length
            ranges.append(NSRange(location: location, length: length))
            location += length
            if index < page.lines.count - 1 {
                location += 1
            }
        }
        return ranges
    }

    static func highlightUTF16Range(for page: ReaderPage?, flash: ReaderHitFlash?) -> NSRange? {
        guard let page, let flash, !flash.anchorRange.isEmpty else {
            return nil
        }
        let ranges = lineUTF16Ranges(for: page)
        var start: Int?
        var end: Int?
        for (index, lineRange) in ranges.enumerated() {
            let line = page.lines[index]
            let lineStart = line.anchorRange.lowerBound
            let lineEnd = line.anchorRange.upperBound
            guard lineEnd > flash.anchorRange.lowerBound,
                  lineStart < flash.anchorRange.upperBound else {
                continue
            }
            let lower = max(lineStart, flash.anchorRange.lowerBound)
            let upper = min(lineEnd, flash.anchorRange.upperBound)
            let localStart = line.text.unicodeScalars.distance(
                from: line.text.unicodeScalars.startIndex,
                to: line.text.unicodeScalars.index(
                    line.text.unicodeScalars.startIndex,
                    offsetBy: lower - lineStart
                )
            )
            let localEnd = line.text.unicodeScalars.distance(
                from: line.text.unicodeScalars.startIndex,
                to: line.text.unicodeScalars.index(
                    line.text.unicodeScalars.startIndex,
                    offsetBy: upper - lineStart
                )
            )
            guard let utf16Start = line.text.utf16Offset(fromCodePoint: localStart),
                  let utf16End = line.text.utf16Offset(fromCodePoint: localEnd) else {
                continue
            }
            let absoluteStart = lineRange.location + utf16Start
            let absoluteEnd = lineRange.location + utf16End
            if start == nil {
                start = absoluteStart
            }
            end = absoluteEnd
        }
        guard let start, let end, start < end else {
            return nil
        }
        return NSRange(location: start, length: end - start)
    }

    static func attributedText(
        for page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme,
        highlightUTF16Ranges: [NSRange] = [],
        annotationHighlights: [(range: NSRange, color: UIColor)] = []
    ) -> NSAttributedString {
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        let naturalLineHeight = CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
        let lineRanges = lineUTF16Ranges(for: page)
        let result = NSMutableAttributedString()
        for (index, line) in page.lines.enumerated() {
            let lineHeight = line.lineHeight ?? baseLineHeight
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 0
            paragraph.paragraphSpacingBefore = 0
            paragraph.paragraphSpacing = max(0, lineHeight - naturalLineHeight)
            paragraph.lineBreakMode = .byWordWrapping
            paragraph.alignment = line.isJustified ? .justified : .left

            let attributed = NSMutableAttributedString(
                attributedString: ReaderTypography.attributedString(
                    line.text,
                    font: font,
                    emphasisRanges: line.emphasisRanges
                )
            )
            attributed.addAttributes(
                [
                    .paragraphStyle: paragraph,
                    .foregroundColor: theme.uiTextColor
                ],
                range: NSRange(location: 0, length: attributed.length)
            )
            if index < lineRanges.count {
                let lineRange = lineRanges[index]
                for highlightUTF16Range in highlightUTF16Ranges {
                    let intersection = NSIntersectionRange(highlightUTF16Range, lineRange)
                    guard intersection.length > 0 else {
                        continue
                    }
                    let local = NSRange(
                        location: intersection.location - lineRange.location,
                        length: intersection.length
                    )
                    attributed.addAttribute(
                        .backgroundColor,
                        value: theme.uiHighlightColor,
                        range: local
                    )
                }
            }
            if index < lineRanges.count {
                let lineRange = lineRanges[index]
                for highlight in annotationHighlights {
                    let intersection = NSIntersectionRange(highlight.range, lineRange)
                    guard intersection.length > 0 else { continue }
                    let local = NSRange(
                        location: intersection.location - lineRange.location,
                        length: intersection.length
                    )
                    attributed.addAttribute(.backgroundColor, value: highlight.color, range: local)
                }
            }
            if index < page.lines.count - 1 {
                let newline = NSMutableAttributedString(
                    attributedString: ReaderTypography.attributedString("\n", font: font)
                )
                newline.addAttributes(
                    [
                        .paragraphStyle: paragraph,
                        .foregroundColor: theme.uiTextColor
                    ],
                    range: NSRange(location: 0, length: newline.length)
                )
                attributed.append(newline)
            }
            result.append(attributed)
        }
        return result
    }
}
