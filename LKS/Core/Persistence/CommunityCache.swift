import Foundation

actor CommunityCache {
    static let publicTTL: TimeInterval = 30 * 60

    struct Entry<Value: Sendable> {
        let value: Value
        let storedAt: Date
    }

    private var commentPages: [CommentQuery: Entry<CommentPage>] = [:]
    private var emojiCatalog: Entry<[CommentEmoji]>?
    var userHomePages: [UserPageKey: Entry<PublicUserPage>] = [:]
    var userBookshelves: [UserPageKey: Entry<PublicBookshelfPage>] = [:]
    var followPages: [FollowPageKey: Entry<FollowPage>] = [:]
    var userFeeds: [UserFeedKey: Entry<DynamicPage>] = [:]
    private let ttl: TimeInterval

    init(ttl: TimeInterval = CommunityCache.publicTTL) {
        self.ttl = ttl
    }

    func commentPage(for query: CommentQuery, now: Date = Date()) -> CommentPage? {
        guard let entry = commentPages[query], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeCommentPage(_ page: CommentPage, for query: CommentQuery, now: Date = Date()) {
        commentPages[query] = Entry(value: page, storedAt: now)
    }

    func emojiCatalog(now: Date = Date()) -> [CommentEmoji]? {
        guard let entry = emojiCatalog, isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeEmojiCatalog(_ emojis: [CommentEmoji], now: Date = Date()) {
        emojiCatalog = Entry(value: emojis, storedAt: now)
    }

    func invalidateCommentPages() {
        commentPages.removeAll()
    }

    func clear() {
        commentPages.removeAll()
        emojiCatalog = nil
        userHomePages.removeAll()
        userBookshelves.removeAll()
        followPages.removeAll()
        userFeeds.removeAll()
    }

    func isFresh(_ storedAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(storedAt) < ttl
    }
}
