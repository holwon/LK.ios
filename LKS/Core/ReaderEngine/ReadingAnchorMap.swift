import Foundation

struct ReadingAnchorMap: Sendable, Hashable {
    struct Block: Sendable, Hashable {
        let index: Int
        let anchorRange: Range<Int>
        let indentCodePoints: Int
        let text: String
    }

    let text: String
    let blocks: [Block]
    let pages: [ReaderPage]
    let charCount: Int

    init(text: String, blocks: [Block] = [], pages: [ReaderPage] = []) {
        self.text = text
        self.blocks = blocks
        self.pages = pages
        charCount = text.unicodeScalars.count
    }

    init?(document: ChapterDocument, pages: [ReaderPage] = []) {
        guard let anchor = document.anchor,
              anchor.coordinateVersion == "reading-text-v1",
              anchor.text.unicodeScalars.count == anchor.charCount,
              let blocks = Self.buildBlocks(document: document, text: anchor.text)
        else {
            return nil
        }
        self.init(text: anchor.text, blocks: blocks, pages: pages)
    }

    func block(at index: Int) -> Block? {
        blocks.indices.contains(index) ? blocks[index] : nil
    }

    func blockIndex(forAnchorOffset offset: Int) -> Int? {
        guard !blocks.isEmpty else {
            return nil
        }
        let clamped = min(max(offset, 0), charCount)
        var low = 0
        var high = blocks.count - 1
        while low <= high {
            let mid = (low + high) / 2
            let range = blocks[mid].anchorRange
            if clamped < range.lowerBound {
                high = mid - 1
            } else if clamped > range.upperBound {
                low = mid + 1
            } else {
                return mid
            }
        }
        return min(max(low, 0), blocks.count - 1)
    }

    func pageIndex(forAnchorOffset offset: Int) -> Int? {
        guard !pages.isEmpty else {
            return nil
        }
        let upperBound = max(charCount, pages.last?.anchorRange.upperBound ?? 0)
        let clamped = min(max(offset, 0), upperBound)
        var low = 0
        var high = pages.count - 1
        while low <= high {
            let mid = (low + high) / 2
            let range = pages[mid].anchorRange
            if clamped < range.lowerBound {
                high = mid - 1
            } else if clamped >= range.upperBound {
                low = mid + 1
            } else {
                return mid
            }
        }
        if let last = pages.indices.last, clamped >= pages[last].anchorRange.upperBound {
            return last
        }
        return min(max(low, 0), pages.count - 1)
    }

    func anchorOffset(forPageIndex index: Int) -> Int? {
        guard pages.indices.contains(index) else {
            return nil
        }
        return pages[index].anchorRange.lowerBound
    }

    func anchorOffset(utf16Offset: Int, inBlock index: Int) -> Int? {
        guard let block = block(at: index),
              let local = block.text.codePointOffset(fromUTF16: utf16Offset)
        else {
            return nil
        }
        return block.anchorRange.lowerBound + local
    }

    func utf16Offset(forAnchorOffset offset: Int, inBlock index: Int) -> Int? {
        guard let block = block(at: index) else {
            return nil
        }
        let local = min(
            max(offset - block.anchorRange.lowerBound, 0),
            block.text.unicodeScalars.count
        )
        return block.text.utf16Offset(fromCodePoint: local)
    }

    func utf16Offset(forAnchorOffset offset: Int) -> Int? {
        text.utf16Offset(fromCodePoint: min(max(offset, 0), charCount))
    }

    func anchorOffset(utf16Offset: Int) -> Int? {
        text.codePointOffset(fromUTF16: utf16Offset)
    }

    private static func buildBlocks(document: ChapterDocument, text: String) -> [Block]? {
        var cursor = text.startIndex
        var result: [Block] = []
        result.reserveCapacity(document.blocks.count)

        for (index, block) in document.blocks.enumerated() {
            switch block {
            case .paragraph(let paragraph):
                if paragraph.text.isEmpty {
                    let offset = codePointOffset(of: cursor, in: text)
                    result.append(
                        Block(
                            index: index,
                            anchorRange: offset..<offset,
                            indentCodePoints: 0,
                            text: ""
                        )
                    )
                    cursor = lineEnd(after: cursor, in: text)
                    continue
                }
                guard let found = text.range(of: paragraph.text, range: cursor..<text.endIndex) else {
                    return nil
                }
                let start = codePointOffset(of: found.lowerBound, in: text)
                let end = codePointOffset(of: found.upperBound, in: text)
                let indent = start - codePointOffset(of: cursor, in: text)
                result.append(
                    Block(
                        index: index,
                        anchorRange: start..<end,
                        indentCodePoints: indent,
                        text: paragraph.text
                    )
                )
                cursor = lineEnd(after: found.upperBound, in: text)
            case .image:
                let offset = codePointOffset(of: cursor, in: text)
                result.append(
                    Block(
                        index: index,
                        anchorRange: offset..<offset,
                        indentCodePoints: 0,
                        text: ""
                    )
                )
                cursor = lineEnd(after: cursor, in: text)
            }
        }
        return result
    }

    private static func codePointOffset(of index: String.Index, in text: String) -> Int {
        text[text.startIndex..<index].unicodeScalars.count
    }

    private static func lineEnd(after index: String.Index, in text: String) -> String.Index {
        guard index < text.endIndex, let newline = text[index...].firstIndex(of: "\n") else {
            return text.endIndex
        }
        return text.index(after: newline)
    }
}

extension String {
    func utf16Offset(fromCodePoint offset: Int) -> Int? {
        guard offset >= 0 else {
            return nil
        }
        if offset == 0 {
            return 0
        }
        var codePoints = 0
        var utf16Count = 0
        for scalar in unicodeScalars {
            if codePoints == offset {
                return utf16Count
            }
            codePoints += 1
            utf16Count += scalar.utf16.count
        }
        return codePoints == offset ? utf16Count : nil
    }

    func codePointOffset(fromUTF16 offset: Int) -> Int? {
        guard offset >= 0, offset <= utf16.count else {
            return nil
        }
        if offset == 0 {
            return 0
        }
        var codePoints = 0
        var utf16Count = 0
        for scalar in unicodeScalars {
            let next = utf16Count + scalar.utf16.count
            if offset < next {
                return codePoints
            }
            utf16Count = next
            codePoints += 1
            if utf16Count == offset {
                return codePoints
            }
        }
        return offset == utf16Count ? codePoints : nil
    }
}
