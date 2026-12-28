import Foundation

struct ReadingChartBucket: Identifiable, Hashable, Sendable {
    let id: String
    let label: String
    let seconds: Int

    init(id: String, label: String, seconds: Int) {
        self.id = id
        self.label = label
        self.seconds = seconds
    }
}

enum ReadingStatsAggregator {
    static func snapshot(
        raw: RawReadingActivity,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> ReadingStatsSnapshot {
        let todayKey = Formatting.dateKey(now, calendar: calendar)
        let total = raw.dailySeconds.values.reduce(0, +)
        return ReadingStatsSnapshot(
            rangeSeconds: total,
            totalSeconds: total,
            todaySeconds: raw.dailySeconds[todayKey] ?? 0,
            streakDays: streakDays(raw: raw, now: now, calendar: calendar),
            readingDays: raw.dailySeconds.count,
            completedChapters: raw.completedChapters.count,
            dailySeconds: raw.dailySeconds,
            topBooks: topBooks(raw: raw, limit: 3),
            year: calendar.component(.year, from: now)
        )
    }

    static func rangeSnapshot(
        raw: RawReadingActivity,
        range: ReadingStatsRange,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> ReadingStatsSnapshot {
        let base = snapshot(raw: raw, now: now, calendar: calendar)
        let keys = Set(days(in: range, from: now, calendar: calendar).map { Formatting.dateKey($0, calendar: calendar) })
        let rangeSeconds: Int
        if range == .all {
            rangeSeconds = base.totalSeconds
        } else {
            rangeSeconds = raw.dailySeconds
                .filter { keys.contains($0.key) }
                .values
                .reduce(0, +)
        }
        return ReadingStatsSnapshot(
            rangeSeconds: rangeSeconds,
            totalSeconds: base.totalSeconds,
            todaySeconds: base.todaySeconds,
            streakDays: base.streakDays,
            readingDays: base.readingDays,
            completedChapters: base.completedChapters,
            dailySeconds: raw.dailySeconds,
            topBooks: base.topBooks,
            year: base.year
        )
    }

    static func streakDays(
        raw: RawReadingActivity,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        var cursor = now
        if (raw.dailySeconds[Formatting.dateKey(now, calendar: calendar)] ?? 0) <= 0 {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: now) else {
                return 0
            }
            cursor = previous
        }
        var streak = 0
        while (raw.dailySeconds[Formatting.dateKey(cursor, calendar: calendar)] ?? 0) > 0 {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previous
        }
        return streak
    }

    static func topBooks(raw: RawReadingActivity, limit: Int) -> [ReadingTopBook] {
        raw.bookSeconds
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map { bookID, seconds in
                ReadingTopBook(
                    bookID: bookID,
                    title: raw.bookTitles[bookID] ?? "书籍 \(bookID)",
                    seconds: seconds,
                    coverURL: raw.bookCovers[bookID].flatMap(URL.init(string:))
                )
            }
    }

    static func chartBuckets(
        raw: RawReadingActivity,
        range: ReadingStatsRange,
        calendar: Calendar = .current,
        now: Date = .now
    ) -> [ReadingChartBucket] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        switch range {
        case .week:
            formatter.dateFormat = "M/d"
            return (0..<7).reversed().compactMap { offset in
                guard let date = calendar.date(byAdding: .day, value: -offset, to: now) else {
                    return nil
                }
                let key = Formatting.dateKey(date, calendar: calendar)
                return ReadingChartBucket(
                    id: key,
                    label: formatter.string(from: date),
                    seconds: raw.dailySeconds[key] ?? 0
                )
            }
        case .month:
            return weekBuckets(raw: raw, calendar: calendar, now: now, weeks: 6, formatter: formatter)
        case .year, .all:
            formatter.dateFormat = "yyyy-MM"
            let months = (0..<12).reversed().compactMap { offset in
                calendar.date(byAdding: .month, value: -offset, to: now)
            }
            return months.map { date in
                let key = formatter.string(from: date)
                let seconds = raw.dailySeconds
                    .filter { $0.key.hasPrefix(key) }
                    .values
                    .reduce(0, +)
                let displayFormatter = DateFormatter()
                displayFormatter.locale = Locale(identifier: "en_US_POSIX")
                displayFormatter.calendar = calendar
                displayFormatter.dateFormat = "M月"
                return ReadingChartBucket(id: key, label: displayFormatter.string(from: date), seconds: seconds)
            }
        }
    }

    private static func weekBuckets(
        raw: RawReadingActivity,
        calendar: Calendar,
        now: Date,
        weeks: Int,
        formatter: DateFormatter
    ) -> [ReadingChartBucket] {
        formatter.dateFormat = "M/d"
        return (0..<weeks).reversed().compactMap { offset in
            guard let end = calendar.date(byAdding: .weekOfYear, value: -offset, to: now),
                  let start = calendar.date(byAdding: .day, value: -6, to: end) else {
                return nil
            }
            var cursor = start
            var seconds = 0
            while cursor <= end {
                seconds += raw.dailySeconds[Formatting.dateKey(cursor, calendar: calendar)] ?? 0
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else {
                    break
                }
                cursor = next
            }
            return ReadingChartBucket(
                id: Formatting.dateKey(end, calendar: calendar),
                label: formatter.string(from: start),
                seconds: seconds
            )
        }
    }

    private static func days(in range: ReadingStatsRange, from now: Date, calendar: Calendar) -> [Date] {
        switch range {
        case .all:
            return []
        case .week, .month, .year:
            switch range {
            case .week:
                // 与「本周」柱状图的 7 天窗口保持一致：以今天结尾的最近 7 天。
                guard let start = calendar.date(byAdding: .day, value: -6, to: now) else {
                    return [now]
                }
                return stride(from: 0, through: 6, by: 1).compactMap { offset in
                    calendar.date(byAdding: .day, value: offset, to: start)
                }
            case .month, .year:
                let components: Set<Calendar.Component>
                switch range {
                case .month:
                    components = [.year, .month]
                case .year:
                    components = [.year]
                default:
                    components = [.era]
                }
                let start: Date
                if let first = rawFirstDay(of: components, from: now, calendar: calendar) {
                    start = first
                } else {
                    start = now
                }
                var days: [Date] = []
                var cursor = start
                while cursor <= now {
                    days.append(cursor)
                    guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else {
                        break
                    }
                    cursor = next
                }
                return days
            case .all:
                return []
            }
        }
    }

    private static func rawFirstDay(of components: Set<Calendar.Component>, from now: Date, calendar: Calendar) -> Date? {
        let dateComponents = calendar.dateComponents(components, from: now)
        switch components {
        case let set where set.contains(.weekOfYear):
            guard let year = dateComponents.yearForWeekOfYear, let week = dateComponents.weekOfYear else {
                return nil
            }
            var dc = DateComponents()
            dc.yearForWeekOfYear = year
            dc.weekOfYear = week
            dc.weekday = 1
            return calendar.date(from: dc)
        case let set where set.contains(.month):
            guard let year = dateComponents.year, let month = dateComponents.month else {
                return nil
            }
            return calendar.date(from: DateComponents(year: year, month: month, day: 1))
        case let set where set.contains(.year):
            guard let year = dateComponents.year else {
                return nil
            }
            return calendar.date(from: DateComponents(year: year, month: 1, day: 1))
        default:
            return nil
        }
    }
}
