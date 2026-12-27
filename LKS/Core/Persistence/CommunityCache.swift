import Foundation

actor CommunityCache {
    static let publicTTL: TimeInterval = 30 * 60
    static let dynamicFeedTTL: TimeInterval = 5 * 60
    static let dynamicDetailTTL: TimeInterval = 30 * 60

    struct Entry<Value: Sendable> {
        let value: Value
        let storedAt: Date
    }

    private var commentPages: [CommentQuery: Entry<CommentPage>] = [:]
    private var paragraphPages: [ParagraphCommentQuery: Entry<ParagraphCommentPage>] = [:]
    private var paragraphReplyPages: [ParagraphCommentReplyQuery: Entry<ParagraphCommentPage>] = [:]
    private var emojiCatalog: Entry<[CommentEmoji]>?
    var userHomePages: [UserPageKey: Entry<PublicUserPage>] = [:]
    var userBookshelves: [UserPageKey: Entry<PublicBookshelfPage>] = [:]
    var followPages: [FollowPageKey: Entry<FollowPage>] = [:]
    var userFeeds: [UserFeedKey: Entry<DynamicPage>] = [:]
    var dynamicFeeds: [DynamicFeedKey: Entry<DynamicPage>] = [:]
    var dynamicDetails: [Int: Entry<DynamicItem>] = [:]
    var dynamicCommentPages: [DynamicCommentQuery: Entry<DynamicCommentPage>] = [:]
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

    func paragraphCommentPage(for query: ParagraphCommentQuery, now: Date = Date()) -> ParagraphCommentPage? {
        guard let entry = paragraphPages[query], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeParagraphCommentPage(
        _ page: ParagraphCommentPage,
        for query: ParagraphCommentQuery,
        now: Date = Date()
    ) {
        paragraphPages[query] = Entry(value: page, storedAt: now)
    }

    func paragraphCommentReplyPage(
        for query: ParagraphCommentReplyQuery,
        now: Date = Date()
    ) -> ParagraphCommentPage? {
        guard let entry = paragraphReplyPages[query], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeParagraphCommentReplyPage(
        _ page: ParagraphCommentPage,
        for query: ParagraphCommentReplyQuery,
        now: Date = Date()
    ) {
        paragraphReplyPages[query] = Entry(value: page, storedAt: now)
    }

    func invalidateParagraphCommentPages() {
        paragraphPages.removeAll()
        paragraphReplyPages.removeAll()
    }

    func clear() {
        commentPages.removeAll()
        paragraphPages.removeAll()
        paragraphReplyPages.removeAll()
        emojiCatalog = nil
        userHomePages.removeAll()
        userBookshelves.removeAll()
        followPages.removeAll()
        userFeeds.removeAll()
        dynamicFeeds.removeAll()
        dynamicDetails.removeAll()
        dynamicCommentPages.removeAll()
    }

    func isFresh(_ storedAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(storedAt) < ttl
    }

    func isFresh(_ storedAt: Date, now: Date, ttl: TimeInterval) -> Bool {
        now.timeIntervalSince(storedAt) < ttl
    }
}
