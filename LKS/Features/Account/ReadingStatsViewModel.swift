import Foundation
import Observation

@MainActor
@Observable
final class ReadingStatsViewModel {
    private(set) var snapshot = ReadingStatsSnapshot()
    private(set) var buckets: [ReadingChartBucket] = []
    private(set) var range: ReadingStatsRange = .week
    private(set) var raw = RawReadingActivity()
    private(set) var isLoading = false

    private let store: ReadingActivityStore
    private let now: () -> Date

    init(store: ReadingActivityStore, now: @escaping () -> Date = { .now }) {
        self.store = store
        self.now = now
    }

    var hasData: Bool {
        snapshot.hasData
    }

    var chartSummary: String {
        guard !buckets.isEmpty, snapshot.rangeSeconds > 0 else {
            return "所选范围内没有阅读记录"
        }
        let parts = buckets
            .filter { $0.seconds > 0 }
            .map { "\($0.label) \(Formatting.shortDuration(seconds: $0.seconds))" }
        guard !parts.isEmpty else {
            return "所选范围内没有阅读记录"
        }
        return "\(range.title)共阅读 \(snapshot.rangeFormatted)，" + parts.joined(separator: "，")
    }

    var yearSummary: YearSummary {
        let calendar = Calendar.current
        let year = snapshot.year ?? calendar.component(.year, from: now())
        let yearPrefix = String(format: "%04d", year)
        let yearSeconds = raw.dailySeconds
            .filter { $0.key.hasPrefix(yearPrefix) }
            .values
            .reduce(0, +)
        let yearDays = raw.dailySeconds.keys.filter { $0.hasPrefix(yearPrefix) }.count
        return YearSummary(
            year: year,
            totalSeconds: yearSeconds,
            readingDays: yearDays,
            completedChapters: snapshot.completedChapters,
            topBookTitle: snapshot.topBooks.first?.title
        )
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        let stored = await store.snapshot()
        recompute(raw: stored)
    }

    func select(range newRange: ReadingStatsRange) async {
        guard range != newRange else {
            return
        }
        range = newRange
        recompute(raw: raw)
    }

    func clear() async {
        await store.clear()
        await load()
    }

    private func recompute(raw updated: RawReadingActivity) {
        raw = updated
        snapshot = ReadingStatsAggregator.rangeSnapshot(raw: updated, range: range, now: now())
        buckets = ReadingStatsAggregator.chartBuckets(raw: updated, range: range, now: now())
    }
}

struct YearSummary: Equatable, Sendable {
    let year: Int
    let totalSeconds: Int
    let readingDays: Int
    let completedChapters: Int
    let topBookTitle: String?

    var totalFormatted: String {
        Formatting.duration(seconds: totalSeconds)
    }
}
