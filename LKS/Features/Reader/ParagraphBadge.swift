import CoreGraphics
import Foundation

struct ReaderParagraphDescriptor: Hashable, Sendable {
    let number: Int
    let anchorRange: Range<Int>
    let commentCount: Int
    let hasHash: Bool
}

struct ParagraphBadgePlacement: Equatable, Sendable {
    let paragraphNo: Int
    let lineIndex: Int
    let count: Int
}

struct ParagraphCommentState: Hashable, Sendable {
    var bodyVersion: Int = 0
    var hashes: [Int: String] = [:]
    var counts: [Int: Int] = [:]
}

enum ParagraphBadgeMapper {
    static func lineParagraphNumbers(
        page: ReaderPage,
        paragraphs: [ReaderParagraphDescriptor]
    ) -> [Int?] {
        page.lines.map { paragraphNumber(for: $0, paragraphs: paragraphs) }
    }

    static func paragraphNumber(
        for line: ReaderLine,
        paragraphs: [ReaderParagraphDescriptor]
    ) -> Int? {
        let lower = line.anchorRange.lowerBound
        let upper = line.anchorRange.upperBound
        for paragraph in paragraphs where paragraph.anchorRange.lowerBound < paragraph.anchorRange.upperBound {
            let pLower = paragraph.anchorRange.lowerBound
            let pUpper = paragraph.anchorRange.upperBound
            if lower < pUpper, upper > pLower {
                return paragraph.number
            }
            if lower >= pLower, lower < pUpper {
                return paragraph.number
            }
        }
        return nil
    }

    static func placements(
        for page: ReaderPage,
        paragraphs: [ReaderParagraphDescriptor]
    ) -> [ParagraphBadgePlacement] {
        let lineNumbers = lineParagraphNumbers(page: page, paragraphs: paragraphs)
        var lastLineByParagraph: [Int: (lineIndex: Int, upper: Int)] = [:]
        for (index, line) in page.lines.enumerated() {
            guard let number = lineNumbers[index] else {
                continue
            }
            if let existing = lastLineByParagraph[number], existing.lineIndex > index {
                continue
            }
            lastLineByParagraph[number] = (index, line.anchorRange.upperBound)
        }
        var result: [ParagraphBadgePlacement] = []
        for paragraph in paragraphs where paragraph.commentCount > 0 {
            guard let last = lastLineByParagraph[paragraph.number],
                  last.upper >= paragraph.anchorRange.upperBound else {
                continue
            }
            result.append(
                ParagraphBadgePlacement(
                    paragraphNo: paragraph.number,
                    lineIndex: last.lineIndex,
                    count: paragraph.commentCount
                )
            )
        }
        return result.sorted { $0.lineIndex < $1.lineIndex }
    }
}

struct ParagraphBadgeFrames: Equatable, Sendable {
    let visual: CGRect
    let hit: CGRect
}

enum ParagraphBadgeLayout {
    static let spacing: CGFloat = 4
    static let hitSize: CGFloat = 44

    static func frames(
        textRect: CGRect,
        lineRect: CGRect,
        visualSize: CGSize,
        contentRect: CGRect,
        viewSize: CGSize
    ) -> ParagraphBadgeFrames {
        let width = max(1, visualSize.width)
        let height = max(1, visualSize.height)
        let centeredY = clamp(
            textRect.midY - height / 2,
            lower: contentRect.minY,
            upper: max(contentRect.minY, contentRect.maxY - height)
        )
        let origin: CGPoint
        let afterTextX = textRect.maxX + spacing
        let marginX = contentRect.maxX + spacing
        if afterTextX + width <= contentRect.maxX {
            origin = CGPoint(x: afterTextX, y: centeredY)
        } else if marginX + width <= viewSize.width - 2 {
            origin = CGPoint(x: marginX, y: centeredY)
        } else {
            let belowY = max(textRect.maxY + 2, lineRect.maxY - height)
            let limitedY = min(belowY, max(textRect.maxY + 2, viewSize.height - height - 2))
            origin = CGPoint(x: contentRect.maxX - width, y: limitedY)
        }
        let visual = CGRect(origin: origin, size: CGSize(width: width, height: height))
        let hit = CGRect(
            x: visual.midX - hitSize / 2,
            y: visual.midY - hitSize / 2,
            width: hitSize,
            height: hitSize
        )
        return ParagraphBadgeFrames(visual: visual, hit: hit)
    }

    private static func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        min(max(value, lower), upper)
    }
}
