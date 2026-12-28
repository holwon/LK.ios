import Foundation

enum AnnotationAnchorResolver {
    struct Resolution {
        let annotation: Annotation
        let start: Int
        let end: Int
        let orphaned: Bool
    }

    static func resolve(_ annotation: Annotation, in document: ChapterDocument) -> Resolution {
        guard annotation.bodyVersion == document.bodyVersion,
              let anchor = document.anchor,
              anchor.coordinateVersion == "reading-text-v1",
              annotation.anchorCoordinate == anchor.coordinateVersion,
              annotation.anchorStart >= 0,
              annotation.anchorEnd <= anchor.charCount,
              annotation.anchorEnd > annotation.anchorStart
        else {
            return resolveByFallback(annotation, in: document)
        }
        let expected = String(annotation.quote.unicodeScalars.prefix(64))
        let scalars = Array(anchor.text.unicodeScalars)
        let anchorText = String(String.UnicodeScalarView(scalars[annotation.anchorStart..<annotation.anchorEnd]))
        guard anchorText == annotation.quote || anchorText.hasPrefix(expected) || expected.hasPrefix(anchorText) else {
            return resolveByFallback(annotation, in: document)
        }
        return Resolution(annotation: annotation, start: annotation.anchorStart, end: annotation.anchorEnd, orphaned: false)
    }

    static func resolveByFallback(_ annotation: Annotation, in document: ChapterDocument) -> Resolution {
        let needle = annotation.quote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else {
            return Resolution(annotation: annotation, start: annotation.anchorStart, end: annotation.anchorEnd, orphaned: true)
        }
        var candidates: [(blockIndex: Int, start: Int, end: Int, hashMatched: Bool)] = []
        for (index, block) in document.blocks.enumerated() {
            guard case .paragraph(let paragraph) = block else {
                continue
            }
            let hashMatched = annotation.paragraphHash?.isEmpty == false
                && paragraph.paragraphHash == annotation.paragraphHash
            let hashMatchesNumber = annotation.paragraphNo == 0 || paragraph.number == annotation.paragraphNo
            guard hashMatchesNumber || hashMatched else {
                continue
            }
            var searchStart = paragraph.text.startIndex
            while let range = paragraph.text.range(of: needle, options: [], range: searchStart..<paragraph.text.endIndex) {
                let lower = paragraph.text.distance(from: paragraph.text.startIndex, to: range.lowerBound)
                let upper = lower + needle.unicodeScalars.count
                let base = paragraph.anchorRange?.lowerBound ?? 0
                candidates.append((index, base + lower, base + upper, hashMatched))
                searchStart = range.upperBound
            }
        }
        if candidates.count == 1 {
            let match = candidates[0]
            return Resolution(annotation: annotation, start: match.start, end: match.end, orphaned: false)
        }
        if let exact = candidates.first(where: { $0.hashMatched && document.blocks.indexForParagraph(number: annotation.paragraphNo) == $0.blockIndex }) {
            return Resolution(annotation: annotation, start: exact.start, end: exact.end, orphaned: false)
        }
        if let preferred = candidates.first(where: { $0.hashMatched }) {
            return Resolution(annotation: annotation, start: preferred.start, end: preferred.end, orphaned: false)
        }
        return Resolution(annotation: annotation, start: annotation.anchorStart, end: annotation.anchorEnd, orphaned: true)
    }
}

private extension Array where Element == ReaderBlock {
    func indexForParagraph(number: Int) -> Int? {
        firstIndex { block in
            guard case .paragraph(let paragraph) = block else { return false }
            return paragraph.number == number
        }
    }
}
