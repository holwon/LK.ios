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

    func attributedDisplayText(settings: ReaderSettings) -> AttributedString {
        let font = UIFont.systemFont(ofSize: settings.fontSize)
        let bold = UIFont.systemFont(ofSize: settings.fontSize, weight: .semibold)
        let display = displayText(traditionalChinese: settings.traditionalChinese)
        let result = NSMutableAttributedString(string: display, attributes: [.font: font])
        let offset = display.hasPrefix("\u{3000}") && indentEm > 0 && !text.hasPrefix("\u{3000}") ? indentEm : 0
        for range in emphasisRanges {
            let nsRange = NSRange(location: range.lowerBound + offset, length: range.count)
            guard nsRange.location >= 0, nsRange.upperBound <= result.length else {
                continue
            }
            result.addAttribute(.font, value: bold, range: nsRange)
        }
        return AttributedString(result)
    }
}
