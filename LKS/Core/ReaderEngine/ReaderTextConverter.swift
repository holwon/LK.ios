import Foundation
import UIKit

enum ReaderChineseText {
    private static let transform = StringTransform("Simplified-Traditional")

    static func convert(_ text: String) -> String {
        convertWithOffsets(text).text
    }

    static func convertWithOffsets(_ text: String) -> (text: String, sourceOffsets: [Int]) {
        var pieces: [String] = []
        pieces.reserveCapacity(text.unicodeScalars.count)
        var offsets = [0]
        var sourceOffset = 0

        for scalar in text.unicodeScalars {
            let character = String(scalar)
            let converted = character.applyingTransform(transform, reverse: false) ?? character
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
}

struct ReaderDisplayText: Sendable {
    let source: String
    let display: String
    let indentScalarCount: Int
    private let indentUTF16Count: Int
    private let sourceOffsets: [Int]?

    init(source: String, indentEm: Int, traditionalChinese: Bool) {
        self.source = source
        let needsIndent = indentEm > 0 && !source.hasPrefix("\u{3000}")
        let indent = needsIndent ? String(repeating: "\u{3000}", count: indentEm) : ""
        indentScalarCount = indent.unicodeScalars.count
        indentUTF16Count = indent.utf16.count

        if traditionalChinese {
            let converted = ReaderChineseText.convertWithOffsets(source)
            display = indent + converted.text
            var offsets = [Int](repeating: 0, count: indentUTF16Count)
            offsets.append(contentsOf: converted.sourceOffsets)
            sourceOffsets = offsets
        } else {
            display = indent + source
            sourceOffsets = nil
        }
    }

    func sourceCodePointOffset(forDisplayUTF16 offset: Int) -> Int {
        let clamped = min(max(offset, 0), display.utf16.count)
        if let sourceOffsets {
            return sourceOffsets[min(clamped, sourceOffsets.count - 1)]
        }
        let local = max(0, clamped - indentUTF16Count)
        return source.codePointOffset(fromUTF16: local) ?? source.unicodeScalars.count
    }
}

extension ParagraphBlock {
    func displayText(traditionalChinese: Bool) -> String {
        let body = traditionalChinese ? ReaderChineseText.convert(text) : text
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
