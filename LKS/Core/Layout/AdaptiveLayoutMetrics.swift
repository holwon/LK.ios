import Foundation

enum AdaptiveLayoutMetrics {
    static let minimumCoverWidth: CGFloat = 112
    static let gridColumnSpacing: CGFloat = 12
    static let gridRowSpacing: CGFloat = 20
    static let readableContentMaxWidth: CGFloat = 820
    static let scrollReaderMaxWidth: CGFloat = 680
    static let spreadGutter: CGFloat = 16

    static func columnCount(
        for availableWidth: CGFloat,
        minimumCoverWidth: CGFloat = minimumCoverWidth,
        spacing: CGFloat = gridColumnSpacing,
        maxColumns: Int = 8
    ) -> Int {
        guard minimumCoverWidth > 0, availableWidth >= minimumCoverWidth else {
            return 1
        }
        let count = Int(((availableWidth + spacing) / (minimumCoverWidth + spacing)).rounded(.down))
        return min(max(1, count), max(1, maxColumns))
    }

    static func spreadPageWidth(for containerWidth: CGFloat) -> CGFloat {
        max(1, (containerWidth - spreadGutter) / 2)
    }

    static func pairedIndices(for spreadIndex: Int, pageCount: Int) -> [Int] {
        let first = spreadIndex * 2
        guard first >= 0, first < pageCount else {
            return []
        }
        let second = first + 1
        return second < pageCount ? [first, second] : [first]
    }

    static func spreadIndex(forPageIndex pageIndex: Int) -> Int {
        max(0, pageIndex / 2)
    }
}
