import Foundation

struct MessageCacheKey: Hashable, Sendable {
    let category: MessageCategory
    let page: Int
    let pageSize: Int
}

actor MessageCache {
    static let messageTTL: TimeInterval = 30

    struct Entry<Value: Sendable> {
        let value: Value
        let storedAt: Date
    }

    private var summary: Entry<MessageSummary>?
    private var pages: [MessageCacheKey: Entry<MessagePage>] = [:]
    private let ttl: TimeInterval

    init(ttl: TimeInterval = MessageCache.messageTTL) {
        self.ttl = ttl
    }

    func cachedSummary(now: Date = Date()) -> MessageSummary? {
        guard let summary, isFresh(summary.storedAt, now: now) else {
            return nil
        }
        return summary.value
    }

    func storeSummary(_ summary: MessageSummary, now: Date = Date()) {
        self.summary = Entry(value: summary, storedAt: now)
    }

    func page(for key: MessageCacheKey, now: Date = Date()) -> MessagePage? {
        guard let entry = pages[key], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storePage(_ page: MessagePage, for key: MessageCacheKey, now: Date = Date()) {
        pages[key] = Entry(value: page, storedAt: now)
    }

    func markCategoryRead(_ category: MessageCategory) {
        let keys = pages.keys.filter { $0.category == category }
        for key in keys {
            guard let entry = pages[key] else {
                continue
            }
            let page = entry.value
            pages[key] = Entry(
                value: MessagePage(
                    items: page.items.map { $0.markingRead() },
                    page: page.page,
                    hasMore: page.hasMore,
                    total: page.total
                ),
                storedAt: entry.storedAt
            )
        }
        if let summary {
            self.summary = Entry(value: summary.value.clearing(category), storedAt: summary.storedAt)
        }
    }

    func markAllRead() {
        for (key, entry) in pages {
            let page = entry.value
            pages[key] = Entry(
                value: MessagePage(
                    items: page.items.map { $0.markingRead() },
                    page: page.page,
                    hasMore: page.hasMore,
                    total: page.total
                ),
                storedAt: entry.storedAt
            )
        }
        if let summary {
            self.summary = Entry(value: .zero, storedAt: summary.storedAt)
        }
    }

    func invalidateCategory(_ category: MessageCategory) {
        let keys = pages.keys.filter { $0.category == category }
        for key in keys {
            pages.removeValue(forKey: key)
        }
    }

    func clear() {
        summary = nil
        pages.removeAll()
    }

    private func isFresh(_ storedAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(storedAt) < ttl
    }
}
