import Foundation

struct ReadingTopBook: Hashable, Sendable {
    let bookID: Int
    let title: String
    let seconds: Int
    let coverURL: URL?

    init(bookID: Int, title: String, seconds: Int, coverURL: URL? = nil) {
        self.bookID = bookID
        self.title = title
        self.seconds = seconds
        self.coverURL = coverURL
    }
}

struct ReadingStatsSnapshot: Hashable, Sendable {
    let rangeSeconds: Int
    let totalSeconds: Int
    let todaySeconds: Int
    let streakDays: Int
    let readingDays: Int
    let completedChapters: Int
    let dailySeconds: [String: Int]
    let topBooks: [ReadingTopBook]
    let year: Int?

    init(
        rangeSeconds: Int = 0,
        totalSeconds: Int = 0,
        todaySeconds: Int = 0,
        streakDays: Int = 0,
        readingDays: Int = 0,
        completedChapters: Int = 0,
        dailySeconds: [String: Int] = [:],
        topBooks: [ReadingTopBook] = [],
        year: Int? = nil
    ) {
        self.rangeSeconds = rangeSeconds
        self.totalSeconds = totalSeconds
        self.todaySeconds = todaySeconds
        self.streakDays = streakDays
        self.readingDays = readingDays
        self.completedChapters = completedChapters
        self.dailySeconds = dailySeconds
        self.topBooks = topBooks
        self.year = year
    }

    static let empty = ReadingStatsSnapshot()

    var hasData: Bool {
        totalSeconds > 0 || completedChapters > 0 || readingDays > 0
    }

    var todayFormatted: String {
        Formatting.duration(seconds: todaySeconds)
    }

    var totalFormatted: String {
        Formatting.duration(seconds: totalSeconds)
    }

    var rangeFormatted: String {
        Formatting.duration(seconds: rangeSeconds)
    }

    var accessibilitySummary: String {
        var parts: [String] = []
        parts.append("累计阅读 \(totalFormatted)")
        parts.append("今日 \(todayFormatted)")
        parts.append("连续 \(streakDays) 天")
        if let longest = dailySeconds.max(by: { $0.value < $1.value }) {
            parts.append("最长的一天是 \(longest.key)，\(Formatting.duration(seconds: longest.value))")
        }
        return parts.joined(separator: "，")
    }
}

enum ReadingStatsRange: String, CaseIterable, Hashable, Sendable {
    case week
    case month
    case year
    case all

    var title: String {
        switch self {
        case .week: "本周"
        case .month: "本月"
        case .year: "本年"
        case .all: "全部"
        }
    }

    var calendarComponent: Calendar.Component {
        switch self {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        case .all: .era
        }
    }
}

enum Formatting {
    static func duration(seconds: Int) -> String {
        let clamped = max(seconds, 0)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        if hours > 0 {
            return "\(hours) 小时 \(minutes) 分钟"
        }
        return "\(minutes) 分钟"
    }

    static func shortDuration(seconds: Int) -> String {
        let clamped = max(seconds, 0)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        if hours > 0 {
            return String(format: "%.1f 小时", Double(clamped) / 3600.0)
        }
        return "\(minutes) 分钟"
    }

    static func dateKey(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 0
        let month = components.month ?? 0
        let day = components.day ?? 0
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func date(fromKey key: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: key)
    }
}
