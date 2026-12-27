import CoreGraphics
import CoreText
import Foundation

struct CoreTextPaginator: ReaderLayoutEngine {
    var justifiesLines = false

    func paginate(document: ChapterDocument, settings: ReaderSettings, size: CGSize) -> [ReaderPage] {
        let contentWidth = floor(ReaderLayoutMetrics.contentWidth(for: size.width, settings: settings))
        let contentHeight = floor(size.height)
        guard contentWidth > 1, contentHeight > 1 else {
            return []
        }

        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        let anchorMap = ReadingAnchorMap(document: document)

        var pages: [ReaderPage] = []
        var lines: [ReaderLine] = []
        var images: [ReaderPageImage] = []
        var pageText = ""
        var usedHeight: CGFloat = 0
        var pageLower = Int.max
        var pageUpper = Int.min
        var anchorCursor = 0

        func flush() {
            guard !lines.isEmpty || !images.isEmpty else {
                return
            }
            let lower = pageLower == Int.max ? anchorCursor : pageLower
            let upper = pageUpper == Int.min ? lower : max(lower, pageUpper)
            pages.append(
                ReaderPage(
                    index: pages.count,
                    lines: lines,
                    images: images,
                    anchorRange: lower..<(upper == lower ? lower + 1 : upper),
                    text: pageText.trimmingCharacters(in: .newlines)
                )
            )
            lines = []
            images = []
            pageText = ""
            usedHeight = 0
            pageLower = Int.max
            pageUpper = Int.min
        }

        for (blockIndex, block) in document.blocks.enumerated() {
            switch block {
            case .paragraph(let paragraph):
                guard !paragraph.text.isEmpty else {
                    continue
                }
                let display = ReaderDisplayText(
                    source: paragraph.text,
                    indentEm: paragraph.indentEm,
                    traditionalChinese: settings.traditionalChinese
                )
                let displayText = display.display
                let displayUTF16 = displayText as NSString
                let mappedBlock = anchorMap?.block(at: blockIndex)
                let baseAnchor = mappedBlock?.anchorRange.lowerBound
                    ?? paragraph.anchorRange?.lowerBound
                    ?? anchorCursor
                let maxAnchor = mappedBlock?.anchorRange.upperBound
                    ?? paragraph.anchorRange?.upperBound
                    ?? (baseAnchor + paragraph.text.unicodeScalars.count)

                if usedHeight > 0 {
                    let spacing = CGFloat(max(0, paragraph.spacingBefore))
                    if usedHeight + spacing + baseLineHeight > contentHeight {
                        flush()
                    } else {
                        usedHeight += spacing
                    }
                }

                let emphasisRanges = Self.shiftEmphasis(
                    paragraph.emphasisRanges,
                    by: display.indentScalarCount
                )
                let attributed = ReaderTypography.attributedString(
                    displayText,
                    font: font,
                    emphasisRanges: emphasisRanges
                )
                let typesetter = CTTypesetterCreateWithAttributedString(attributed)
                var start = 0
                while start < attributed.length {
                    let suggested = CTTypesetterSuggestLineBreak(typesetter, start, Double(contentWidth))
                    let count = max(1, min(Int(suggested), attributed.length - start))
                    let ctLine = CTTypesetterCreateLine(
                        typesetter,
                        CFRange(location: start, length: count)
                    )
                    var ascent: CGFloat = 0
                    var descent: CGFloat = 0
                    var leading: CGFloat = 0
                    _ = CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading)
                    let lineHeight = max(baseLineHeight, ascent + descent + leading)
                    let lineText = displayUTF16.substring(
                        with: NSRange(location: start, length: count)
                    )
                    let lineEmphasis = Self.lineEmphasisRanges(
                        emphasisRanges: emphasisRanges,
                        displayText: displayText,
                        utf16Start: start,
                        utf16Length: count
                    )

                    let localStart = display.sourceCodePointOffset(forDisplayUTF16: start)
                    let localEnd = max(
                        localStart,
                        display.sourceCodePointOffset(forDisplayUTF16: start + count)
                    )
                    let anchorLower = min(maxAnchor, baseAnchor + localStart)
                    let anchorUpper = min(maxAnchor, max(anchorLower, baseAnchor + localEnd))

                    if usedHeight + lineHeight > contentHeight, !lines.isEmpty || !images.isEmpty {
                        flush()
                    }

                    let isParagraphEnd = start + count >= attributed.length
                    let shouldJustify = justifiesLines && !isParagraphEnd && count > 1
                    lines.append(
                        ReaderLine(
                            text: lineText,
                            anchorRange: anchorLower..<anchorUpper,
                            lineHeight: lineHeight,
                            isJustified: shouldJustify,
                            emphasisRanges: lineEmphasis
                        )
                    )
                    pageText += lineText
                    usedHeight += lineHeight
                    pageLower = min(pageLower, anchorLower)
                    pageUpper = max(pageUpper, anchorUpper)
                    start += count
                    if start >= attributed.length {
                        pageText += "\n"
                    }
                }

                usedHeight = min(contentHeight, usedHeight + CGFloat(max(0, paragraph.spacingAfter)))
                anchorCursor = max(anchorCursor, maxAnchor + 1)

            case .image(let image):
                let aspect = image.aspectRatio.isFinite && image.aspectRatio > 0.05
                    ? image.aspectRatio
                    : 2.0 / 3.0
                let imageHeight = min(contentHeight, contentWidth / CGFloat(aspect))
                if usedHeight + imageHeight > contentHeight, !lines.isEmpty || !images.isEmpty {
                    flush()
                }
                let mappedBlock = anchorMap?.block(at: blockIndex)
                let anchorOffset = mappedBlock?.anchorRange.lowerBound
                    ?? image.anchorOffset
                    ?? anchorCursor
                images.append(
                    ReaderPageImage(
                        assetID: image.assetID,
                        sourceURL: image.sourceURL,
                        aspectRatio: image.aspectRatio,
                        anchorOffset: anchorOffset
                    )
                )
                usedHeight += imageHeight
                pageLower = min(pageLower, anchorOffset)
                pageUpper = max(pageUpper, anchorOffset)
                anchorCursor = max(anchorCursor, anchorOffset + 1)
                flush()
            }
        }

        flush()

        if pages.isEmpty {
            pages.append(
                ReaderPage(index: 0, lines: [], images: [], anchorRange: 0..<0, text: "")
            )
        } else if pages.count > 1,
                  let lastIndex = pages.indices.last,
                  pages[lastIndex].images.isEmpty,
                  pages[lastIndex].lines.count > 1 {
            let last = pages[lastIndex]
            let naturalHeight = last.lines.reduce(CGFloat(0)) { total, line in
                total + (line.lineHeight ?? baseLineHeight)
            }
            let remaining = contentHeight - naturalHeight
            if remaining > baseLineHeight * 0.5 {
                let extra = remaining / CGFloat(last.lines.count - 1)
                let expanded = last.lines.enumerated().map { position, line in
                    ReaderLine(
                        text: line.text,
                        anchorRange: line.anchorRange,
                        lineHeight: (line.lineHeight ?? baseLineHeight) + (position > 0 ? extra : 0),
                        isJustified: line.isJustified,
                        emphasisRanges: line.emphasisRanges
                    )
                }
                pages[lastIndex] = ReaderPage(
                    index: last.index,
                    lines: expanded,
                    images: last.images,
                    anchorRange: last.anchorRange,
                    text: last.text,
                    topOffset: min(remaining * 0.12, baseLineHeight * 0.4)
                )
            }
        }

        return pages
    }

    private static func shiftEmphasis(_ ranges: [Range<Int>], by offset: Int) -> [Range<Int>] {
        guard offset > 0 else {
            return ranges
        }
        return ranges.map { ($0.lowerBound + offset)..<($0.upperBound + offset) }
    }

    private static func lineEmphasisRanges(
        emphasisRanges: [Range<Int>],
        displayText: String,
        utf16Start: Int,
        utf16Length: Int
    ) -> [Range<Int>] {
        guard !emphasisRanges.isEmpty,
              let lower = displayText.codePointOffset(fromUTF16: utf16Start),
              let upper = displayText.codePointOffset(fromUTF16: utf16Start + utf16Length),
              upper > lower else {
            return []
        }
        return emphasisRanges.compactMap { range in
            let start = max(range.lowerBound, lower)
            let end = min(range.upperBound, upper)
            guard start < end else {
                return nil
            }
            return (start - lower)..<(end - lower)
        }
    }
}

enum ReaderTypography {
    static func font(size: CGFloat) -> CTFont {
        if let font = CTFontCreateUIFontForLanguage(.system, size, "zh-Hans" as CFString) {
            return font
        }
        return CTFontCreateWithName("PingFangSC-Regular" as CFString, size, nil)
    }

    static func lineHeight(settings: ReaderSettings, font: CTFont) -> CGFloat {
        let intrinsic = CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
        return max(intrinsic, CGFloat(settings.fontSize) * CGFloat(settings.lineHeight))
    }

    static func boldFont(from font: CTFont) -> CTFont {
        let traits = CTFontSymbolicTraits.traitBold
        return CTFontCreateCopyWithSymbolicTraits(font, 0, nil, traits, traits) ?? font
    }

    static func attributedString(
        _ text: String,
        font: CTFont,
        emphasisRanges: [Range<Int>] = []
    ) -> NSAttributedString {
        let result = NSMutableAttributedString(
            string: text,
            attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
        )
        guard !emphasisRanges.isEmpty else {
            return result
        }
        let bold = boldFont(from: font)
        let nsText = text as NSString
        for range in emphasisRanges {
            guard let lower = text.utf16Offset(fromCodePoint: range.lowerBound),
                  let upper = text.utf16Offset(fromCodePoint: range.upperBound),
                  upper > lower,
                  upper <= nsText.length else {
                continue
            }
            result.addAttribute(
                NSAttributedString.Key(kCTFontAttributeName as String),
                value: bold,
                range: NSRange(location: lower, length: upper - lower)
            )
        }
        return result
    }
}

enum ReaderLayoutMetrics {
    static func horizontalInset(for width: ReaderWidth) -> CGFloat {
        switch width {
        case .narrow:
            28
        case .standard:
            20
        case .wide:
            12
        }
    }

    static func contentWidth(for viewportWidth: CGFloat, settings: ReaderSettings) -> CGFloat {
        max(1, viewportWidth - horizontalInset(for: settings.contentWidth) * 2)
    }
}

