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

    private struct DMConversationKey: Hashable, Sendable {
        let accountUID: Int
        let page: Int
        let pageSize: Int
    }

    private struct DMMessageKey: Hashable, Sendable {
        let accountUID: Int
        let peerUID: Int
        let page: Int
        let pageSize: Int
    }

    private var summary: Entry<MessageSummary>?
    private var pages: [MessageCacheKey: Entry<MessagePage>] = [:]
    private var dmConversations: [DMConversationKey: Entry<DMPage>] = [:]
    private var dmMessages: [DMMessageKey: Entry<DMMessagePage>] = [:]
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
        if category == .dm {
            for key in Array(dmConversations.keys) {
                guard let entry = dmConversations[key] else {
                    continue
                }
                let page = entry.value
                dmConversations[key] = Entry(
                    value: DMPage(
                        items: page.items.map { $0.markingRead() },
                        page: page.page,
                        hasMore: page.hasMore,
                        total: page.total
                    ),
                    storedAt: entry.storedAt
                )
            }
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
        for key in Array(dmConversations.keys) {
            guard let entry = dmConversations[key] else {
                continue
            }
            let page = entry.value
            dmConversations[key] = Entry(
                value: DMPage(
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

    func dmConversationPage(
        accountUID: Int,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) -> DMPage? {
        let key = DMConversationKey(accountUID: accountUID, page: page, pageSize: pageSize)
        guard let entry = dmConversations[key], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeDMConversationPage(
        _ value: DMPage,
        accountUID: Int,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) {
        let key = DMConversationKey(accountUID: accountUID, page: page, pageSize: pageSize)
        dmConversations[key] = Entry(value: value, storedAt: now)
    }

    func dmMessagePage(
        accountUID: Int,
        peerUID: Int,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) -> DMMessagePage? {
        let key = DMMessageKey(accountUID: accountUID, peerUID: peerUID, page: page, pageSize: pageSize)
        guard let entry = dmMessages[key], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeDMMessagePage(
        _ value: DMMessagePage,
        accountUID: Int,
        peerUID: Int,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) {
        let key = DMMessageKey(accountUID: accountUID, peerUID: peerUID, page: page, pageSize: pageSize)
        dmMessages[key] = Entry(value: value, storedAt: now)
    }

    func invalidateDMMessagePages(accountUID: Int, peerUID: Int) {
        let keys = dmMessages.keys.filter { $0.accountUID == accountUID && $0.peerUID == peerUID }
        for key in keys {
            dmMessages.removeValue(forKey: key)
        }
    }

    func invalidateDMConversationPages(accountUID: Int) {
        let keys = dmConversations.keys.filter { $0.accountUID == accountUID }
        for key in keys {
            dmConversations.removeValue(forKey: key)
        }
    }

    func clear() {
        summary = nil
        pages.removeAll()
        dmConversations.removeAll()
        dmMessages.removeAll()
    }

    private func isFresh(_ storedAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(storedAt) < ttl
    }
}
