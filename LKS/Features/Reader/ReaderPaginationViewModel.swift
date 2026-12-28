import Foundation
import Observation

enum ReaderChapterEntry: Equatable, Sendable {
    case start
    case end
    case preserve
    case restore(anchorOffset: Int?, progressPercent: Double)
}

enum ReaderPageTurn: Equatable, Sendable {
    case page
    case previousChapter
    case nextChapter
    case none
}

@MainActor
@Observable
final class ReaderPaginationViewModel {
    private(set) var pages: [ReaderPage] = []
    private(set) var currentPageIndex = 0
    private(set) var chapterID: Int?
    private(set) var canGoPreviousChapter = false
    private(set) var canGoNextChapter = false
    private(set) var layoutVersion = 0

    var pageCount: Int {
        pages.count
    }

    var currentPage: ReaderPage? {
        pages.indices.contains(currentPageIndex) ? pages[currentPageIndex] : nil
    }

    var pageNumberText: String {
        let count = max(pageCount, 1)
        let current = min(currentPageIndex + 1, count)
        return "第 \(current) / \(count) 页"
    }

    var sliderValue: Double {
        Double(currentPageIndex)
    }

    var sliderRange: ClosedRange<Double> {
        0...Double(max(pageCount - 1, 1))
    }

    var progress: Double {
        guard pageCount > 1 else {
            return 0
        }
        return Double(currentPageIndex) / Double(pageCount - 1)
    }

    func configure(
        pages: [ReaderPage],
        chapterID: Int,
        canGoPreviousChapter: Bool,
        canGoNextChapter: Bool,
        entry: ReaderChapterEntry
    ) {
        let previousChapterID = self.chapterID
        let previousAnchor = currentPage?.anchorRange.lowerBound
        let previousProgress = progress
        let previousIndex = currentPageIndex

        self.pages = pages
        self.chapterID = chapterID
        self.canGoPreviousChapter = canGoPreviousChapter
        self.canGoNextChapter = canGoNextChapter
        layoutVersion += 1

        guard !pages.isEmpty else {
            currentPageIndex = 0
            return
        }

        switch entry {
        case .start:
            currentPageIndex = 0
        case .end:
            currentPageIndex = pages.count - 1
        case .preserve:
            if previousChapterID == chapterID, let previousAnchor,
               let index = pageIndex(containing: previousAnchor) {
                currentPageIndex = index
            } else if previousChapterID == chapterID {
                currentPageIndex = Int(
                    (previousProgress * Double(pages.count - 1)).rounded()
                )
            } else {
                currentPageIndex = min(previousIndex, pages.count - 1)
            }
        case .restore(let anchorOffset, let progressPercent):
            if let anchorOffset, let index = pageIndex(containing: anchorOffset) {
                currentPageIndex = index
            } else {
                currentPageIndex = Int(
                    (clampedPercent(progressPercent) * Double(pages.count - 1)).rounded()
                )
            }
        }
    }

    func goToPage(_ index: Int) {
        guard !pages.isEmpty else {
            currentPageIndex = 0
            return
        }
        currentPageIndex = min(max(0, index), pages.count - 1)
    }

    func updateChapterNavigation(canGoPreviousChapter: Bool, canGoNextChapter: Bool) {
        self.canGoPreviousChapter = canGoPreviousChapter
        self.canGoNextChapter = canGoNextChapter
    }

    func goToAnchor(_ offset: Int) {
        guard let index = ReadingAnchorMap(text: "", pages: pages).pageIndex(forAnchorOffset: offset) else {
            return
        }
        goToPage(index)
    }

    func advance() -> ReaderPageTurn {
        guard !pages.isEmpty else {
            return .none
        }
        if currentPageIndex + 1 < pages.count {
            currentPageIndex += 1
            return .page
        }
        return canGoNextChapter ? .nextChapter : .none
    }

    func retreat() -> ReaderPageTurn {
        guard !pages.isEmpty else {
            return .none
        }
        if currentPageIndex > 0 {
            currentPageIndex -= 1
            return .page
        }
        return canGoPreviousChapter ? .previousChapter : .none
    }

    private func pageIndex(containing offset: Int) -> Int? {
        ReadingAnchorMap(text: "", pages: pages).pageIndex(forAnchorOffset: offset)
    }

    private func clampedPercent(_ percent: Double) -> Double {
        guard percent.isFinite else {
            return 0
        }
        return min(max(percent, 0), 100) / 100
    }
}
