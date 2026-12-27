import Foundation

struct DynamicFeedKey: Hashable, Sendable {
    let tab: DynamicFeedTab
    let cursor: String?
    let page: Int
    let pageSize: Int
}

extension CommunityCache {
    func dynamicFeed(
        for tab: DynamicFeedTab,
        cursor: String?,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) -> DynamicPage? {
        let key = DynamicFeedKey(tab: tab, cursor: cursor, page: page, pageSize: pageSize)
        guard let entry = dynamicFeeds[key],
              isFresh(entry.storedAt, now: now, ttl: CommunityCache.dynamicFeedTTL)
        else {
            return nil
        }
        return entry.value
    }

    func storeDynamicFeed(
        _ result: DynamicPage,
        for tab: DynamicFeedTab,
        cursor: String?,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) {
        let key = DynamicFeedKey(tab: tab, cursor: cursor, page: page, pageSize: pageSize)
        dynamicFeeds[key] = Entry(value: result, storedAt: now)
    }

    func invalidateDynamicFeeds(tab: DynamicFeedTab? = nil) {
        if let tab {
            dynamicFeeds = dynamicFeeds.filter { $0.key.tab != tab }
        } else {
            dynamicFeeds.removeAll()
        }
    }

    func dynamicDetail(for dynamicID: Int, now: Date = Date()) -> DynamicItem? {
        guard let entry = dynamicDetails[dynamicID],
              isFresh(entry.storedAt, now: now, ttl: CommunityCache.dynamicDetailTTL)
        else {
            return nil
        }
        return entry.value
    }

    func storeDynamicDetail(_ item: DynamicItem, now: Date = Date()) {
        dynamicDetails[item.id] = Entry(value: item, storedAt: now)
    }

    func invalidateDynamicDetail(for dynamicID: Int) {
        dynamicDetails.removeValue(forKey: dynamicID)
    }
}
