import Foundation
import Testing
@testable import LKS

struct AdaptiveLayoutMetricsTests {
    @Test func gridColumnsGrowWithWidth() {
        #expect(AdaptiveLayoutMetrics.columnCount(for: 300) == 2)
        #expect(AdaptiveLayoutMetrics.columnCount(for: 376) == 3)
        #expect(AdaptiveLayoutMetrics.columnCount(for: 800) == 6)
        #expect(AdaptiveLayoutMetrics.columnCount(for: 60) == 1)
    }

    @Test func spreadPageWidthReservesGutter() {
        #expect(AdaptiveLayoutMetrics.spreadPageWidth(for: 800) == 392)
        #expect(AdaptiveLayoutMetrics.spreadIndex(forPageIndex: 0) == 0)
        #expect(AdaptiveLayoutMetrics.spreadIndex(forPageIndex: 3) == 1)
    }

    @Test func spreadPairsPagesAndKeepsTrailingSingle() {
        #expect(AdaptiveLayoutMetrics.pairedIndices(for: 0, pageCount: 5) == [0, 1])
        #expect(AdaptiveLayoutMetrics.pairedIndices(for: 2, pageCount: 5) == [4])
        #expect(AdaptiveLayoutMetrics.pairedIndices(for: 3, pageCount: 5).isEmpty)
    }
}
