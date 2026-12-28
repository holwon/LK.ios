import Foundation

struct ReaderHitFlash: Equatable, Sendable {
    let chapterID: Int
    let anchorRange: Range<Int>

    init(chapterID: Int, anchorRange: Range<Int>) {
        self.chapterID = chapterID
        self.anchorRange = anchorRange
    }

    func contains(anchorOffset: Int) -> Bool {
        anchorRange.contains(anchorOffset)
    }
}
