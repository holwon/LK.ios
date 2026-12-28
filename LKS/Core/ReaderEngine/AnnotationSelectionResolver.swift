import SwiftUI
import UIKit

struct AnnotationSelection: Equatable, Sendable {
    let paragraphNo: Int
    let paragraphHash: String?
    let quote: String
    let anchorStart: Int
    let anchorEnd: Int
    let paragraphStartUTF16: Int
    let paragraphEndUTF16: Int
    let displayRange: NSRange

    var validationError: String? {
        if quote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "请选择正文文字"
        }
        return nil
    }
}

enum AnnotationSelectionResolver {
    static func resolve(
        range: NSRange,
        in textView: UITextView,
        page: ReaderPage,
        paragraphs: [ReaderParagraphDescriptor],
        document: ChapterDocument,
        settings: ReaderSettings
    ) -> AnnotationSelection? {
        guard range.length > 0,
              let attributed = textView.attributedText,
              range.location >= 0,
              range.upperBound <= attributed.length else {
            return nil
        }
        let lineRanges = ReaderTextPageView.lineUTF16Ranges(for: page)
        var matchedLineIndex: Int?
        var matchedParagraphNo: Int?
        for (index, lineRange) in lineRanges.enumerated() {
            guard index < page.lines.count else { continue }
            let intersection = NSIntersectionRange(range, lineRange)
            guard intersection.length > 0 else { continue }
            guard let descriptor = paragraphs.first(where: {
                page.lines[index].anchorRange.lowerBound >= $0.anchorRange.lowerBound
                    && page.lines[index].anchorRange.lowerBound < $0.anchorRange.upperBound
            }) else {
                return nil
            }
            if let matchedParagraphNo, matchedParagraphNo != descriptor.number {
                return nil
            }
            matchedLineIndex = index
            matchedParagraphNo = descriptor.number
        }
        guard let matchedLineIndex, let matchedParagraphNo else {
            return nil
        }
        let paragraphBlock = document.blocks.compactMap { block -> ParagraphBlock? in
            guard case .paragraph(let paragraph) = block, paragraph.number == matchedParagraphNo else {
                return nil
            }
            return paragraph
        }.first
        guard let paragraphBlock, !paragraphBlock.text.isEmpty else {
            return nil
        }

        let selectedText = (attributed.string as NSString).substring(with: range)
        let quote = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !quote.isEmpty else {
            return nil
        }
        let lineStart = lineRanges[matchedLineIndex].location
        let localStart = max(0, range.location - lineStart)
        let localEnd = max(0, range.upperBound - lineStart)
        let lineText = page.lines[matchedLineIndex].text
        let utf16 = Array(lineText.utf16)
        guard localStart < utf16.count, localEnd <= utf16.count, localStart < localEnd else {
            return nil
        }
        let leadTrim = localStart + countLeadingWhitespace(utf16[localStart..<localEnd])
        let tailTrim = localEnd - countTrailingWhitespace(utf16[localStart..<localEnd])
        guard leadTrim < tailTrim else {
            return nil
        }
        let trimmedSelected = String(decoding: utf16[leadTrim..<tailTrim], as: UTF16.self)
        guard trimmedSelected == quote else {
            return nil
        }
        guard let startCodePoint = lineText.codePointOffset(fromUTF16: leadTrim),
              let endCodePoint = lineText.codePointOffset(fromUTF16: tailTrim) else {
            return nil
        }
        let anchorBase = page.lines[matchedLineIndex].anchorRange.lowerBound
        let anchorStart = anchorBase + startCodePoint
        let anchorEnd = anchorBase + endCodePoint
        let paragraphStartUTF16 = paragraphBlock.text.utf16Offset(fromCodePoint: 0) ?? 0
        let paragraphEndUTF16 = paragraphBlock.text.utf16.count
        let displayRange = NSRange(location: leadTrim, length: tailTrim - leadTrim)
        return AnnotationSelection(
            paragraphNo: matchedParagraphNo,
            paragraphHash: paragraphBlock.paragraphHash,
            quote: trimmedSelected,
            anchorStart: anchorStart,
            anchorEnd: anchorEnd,
            paragraphStartUTF16: paragraphStartUTF16,
            paragraphEndUTF16: paragraphEndUTF16,
            displayRange: displayRange
        )
    }

    private static func countLeadingWhitespace(_ slice: ArraySlice<UInt16>) -> Int {
        var count = 0
        for unit in slice {
            guard isWhitespace(unit) else { break }
            count += 1
        }
        return count
    }

    private static func countTrailingWhitespace(_ slice: ArraySlice<UInt16>) -> Int {
        var count = 0
        for unit in slice.reversed() {
            guard isWhitespace(unit) else { break }
            count += 1
        }
        return count
    }

    private static func isWhitespace(_ unit: UInt16) -> Bool {
        unit == 0x20 || unit == 0x3000 || unit == 0x09 || unit == 0x0A || unit == 0x0D
    }
}
