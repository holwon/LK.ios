import Foundation
import UIKit

enum ReaderChineseText {
    private static let toTraditional = StringTransform("Simplified-Traditional")

    static func convert(_ text: String, traditionalChinese: Bool) -> String {
        convertWithOffsets(text, traditionalChinese: traditionalChinese).text
    }

    static func convertWithOffsets(
        _ text: String,
        traditionalChinese: Bool
    ) -> (text: String, sourceOffsets: [Int]) {
        let convertedText = convertText(text, traditionalChinese: traditionalChinese)
        let sourceScalars = text.unicodeScalars
        let convertedScalars = convertedText.unicodeScalars

        if sourceScalars.count == convertedScalars.count {
            var offsets = [0]
            offsets.reserveCapacity(convertedText.utf16.count + 1)
            for (index, scalar) in convertedScalars.enumerated() {
                let utf16Count = scalar.utf16.count
                let nextSourceOffset = index + 1
                for unit in 1...utf16Count {
                    offsets.append(unit == utf16Count ? nextSourceOffset : index)
                }
            }
            return (convertedText, offsets)
        }

        var pieces: [String] = []
        pieces.reserveCapacity(text.unicodeScalars.count)
        var offsets = [0]
        var sourceOffset = 0

        for scalar in text.unicodeScalars {
            let converted = convertText(String(scalar), traditionalChinese: traditionalChinese)
            pieces.append(converted)
            let convertedUTF16 = converted.utf16.count
            let nextSourceOffset = sourceOffset + 1
            if convertedUTF16 == 0 {
                offsets[offsets.count - 1] = nextSourceOffset
            } else {
                for unit in 1...convertedUTF16 {
                    offsets.append(unit == convertedUTF16 ? nextSourceOffset : sourceOffset)
                }
            }
            sourceOffset = nextSourceOffset
        }

        return (pieces.joined(), offsets)
    }

    private static func convertText(_ text: String, traditionalChinese: Bool) -> String {
        if traditionalChinese {
            return text.applyingTransform(toTraditional, reverse: false) ?? text
        }
        return ReaderChineseConverter.toSimplified(text)
    }
}

struct ReaderDisplayText: Sendable {
    let source: String
    let display: String
    let indentScalarCount: Int
    private let sourceOffsets: [Int]

    init(source: String, indentEm: Int, traditionalChinese: Bool) {
        self.source = source
        let needsIndent = indentEm > 0 && !source.hasPrefix("\u{3000}")
        let indent = needsIndent ? String(repeating: "\u{3000}", count: indentEm) : ""
        indentScalarCount = indent.unicodeScalars.count

        let converted = ReaderChineseText.convertWithOffsets(
            source,
            traditionalChinese: traditionalChinese
        )
        display = indent + converted.text
        var offsets = [Int](repeating: 0, count: indent.utf16.count)
        offsets.append(contentsOf: converted.sourceOffsets)
        sourceOffsets = offsets
    }

    func sourceCodePointOffset(forDisplayUTF16 offset: Int) -> Int {
        let clamped = min(max(offset, 0), display.utf16.count)
        return sourceOffsets[min(clamped, sourceOffsets.count - 1)]
    }
}

extension ParagraphBlock {
    func displayText(traditionalChinese: Bool) -> String {
        let body = ReaderChineseText.convert(text, traditionalChinese: traditionalChinese)
        guard indentEm > 0, !text.hasPrefix("\u{3000}") else {
            return body
        }
        return String(repeating: "\u{3000}", count: indentEm) + body
    }

    func attributedDisplayText(
        settings: ReaderSettings,
        highlightUTF16Ranges: [NSRange] = [],
        highlightColor: UIColor? = nil,
        annotationHighlights: [(range: NSRange, color: UIColor)] = []
    ) -> AttributedString {
        let display = ReaderDisplayText(
            source: text,
            indentEm: indentEm,
            traditionalChinese: settings.traditionalChinese
        )
        return AttributedString(
            attributedDisplayText(
                display: display,
                settings: settings,
                highlightUTF16Ranges: highlightUTF16Ranges,
                highlightColor: highlightColor,
                annotationHighlights: annotationHighlights
            )
        )
    }

    func attributedDisplayText(
        settings: ReaderSettings,
        highlightUTF16Range: NSRange,
        highlightColor: UIColor? = nil
    ) -> AttributedString {
        attributedDisplayText(
            settings: settings,
            highlightUTF16Ranges: [highlightUTF16Range],
            highlightColor: highlightColor
        )
    }

    func attributedDisplayText(
        display: ReaderDisplayText,
        settings: ReaderSettings,
        highlightUTF16Ranges: [NSRange] = [],
        highlightColor: UIColor? = nil,
        annotationHighlights: [(range: NSRange, color: UIColor)] = []
    ) -> NSMutableAttributedString {
        let font = UIFont.systemFont(ofSize: settings.fontSize)
        let bold = UIFont.systemFont(ofSize: settings.fontSize, weight: .semibold)
        let result = NSMutableAttributedString(string: display.display, attributes: [.font: font])
        let indentScalarCount = display.display.hasPrefix("\u{3000}") && indentEm > 0 && !text.hasPrefix("\u{3000}")
            ? indentEm
            : 0
        let indentUTF16Count = indentScalarCount * 2
        for range in emphasisRanges {
            let nsRange = NSRange(location: range.lowerBound + indentUTF16Count, length: range.count)
            guard nsRange.location >= 0, nsRange.upperBound <= result.length else {
                continue
            }
            result.addAttribute(.font, value: bold, range: nsRange)
        }
        if let highlightColor {
            let utf16 = Array(display.display.utf16)
            let reverse = StringTransform("Traditional-Simplified")
            for highlightUTF16Range in highlightUTF16Ranges where highlightUTF16Range.length > 0 {
                let start = min(max(highlightUTF16Range.location, 0), utf16.count)
                let end = min(start + highlightUTF16Range.length, utf16.count)
                guard start < end else {
                    continue
                }
                let highlight: NSRange
                if settings.traditionalChinese {
                    let prefix = String(decoding: utf16[..<start], as: UTF16.self)
                    let slice = String(decoding: utf16[start..<end], as: UTF16.self)
                    let convertedPrefix = prefix.applyingTransform(reverse, reverse: false) ?? prefix
                    let convertedSlice = slice.applyingTransform(reverse, reverse: false) ?? slice
                    highlight = NSRange(
                        location: convertedPrefix.utf16.count,
                        length: convertedSlice.utf16.count
                    )
                } else {
                    highlight = NSRange(location: start, length: end - start)
                }
                if highlight.location >= 0, highlight.upperBound <= result.length {
                    result.addAttribute(.backgroundColor, value: highlightColor, range: highlight)
                }
            }
        }
        for highlight in annotationHighlights where highlight.range.length > 0 {
            let start = min(max(highlight.range.location, 0), result.length)
            let end = min(start + highlight.range.length, result.length)
            guard start < end else { continue }
            let highlightRange: NSRange
            if settings.traditionalChinese {
                let utf16 = Array(display.display.utf16)
                let prefix = String(decoding: utf16[..<start], as: UTF16.self)
                let slice = String(decoding: utf16[start..<end], as: UTF16.self)
                let reverse = StringTransform("Traditional-Simplified")
                let convertedPrefix = prefix.applyingTransform(reverse, reverse: false) ?? prefix
                let convertedSlice = slice.applyingTransform(reverse, reverse: false) ?? slice
                highlightRange = NSRange(location: convertedPrefix.utf16.count, length: convertedSlice.utf16.count)
            } else {
                highlightRange = NSRange(location: start, length: end - start)
            }
            if highlightRange.location >= 0, highlightRange.upperBound <= result.length {
                result.addAttribute(.backgroundColor, value: highlight.color, range: highlightRange)
            }
        }
        return result
    }
}
