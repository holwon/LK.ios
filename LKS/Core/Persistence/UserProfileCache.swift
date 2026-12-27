import Foundation

enum FollowListKind: String, Hashable, Sendable {
    case following
    case followers
}

struct UserPageKey: Hashable, Sendable {
    let uid: Int
    let page: Int
    let pageSize: Int
}

struct FollowPageKey: Hashable, Sendable {
    let kind: FollowListKind
    let uid: Int
    let page: Int
    let pageSize: Int
}

struct UserFeedKey: Hashable, Sendable {
    let uid: Int
    let cursor: String?
    let page: Int
    let pageSize: Int
}

extension CommunityCache {
    func userHome(for uid: Int, booksPage: Int, pageSize: Int, now: Date = Date()) -> PublicUserPage? {
        let key = UserPageKey(uid: uid, page: booksPage, pageSize: pageSize)
        guard let entry = userHomePages[key], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeUserHome(
        _ page: PublicUserPage,
        for uid: Int,
        booksPage: Int,
        pageSize: Int,
        now: Date = Date()
    ) {
        let key = UserPageKey(uid: uid, page: booksPage, pageSize: pageSize)
        userHomePages[key] = Entry(value: page, storedAt: now)
    }

    func userBookshelf(for uid: Int, page: Int, pageSize: Int, now: Date = Date()) -> PublicBookshelfPage? {
        let key = UserPageKey(uid: uid, page: page, pageSize: pageSize)
        guard let entry = userBookshelves[key], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeUserBookshelf(
        _ bookshelf: PublicBookshelfPage,
        for uid: Int,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) {
        let key = UserPageKey(uid: uid, page: page, pageSize: pageSize)
        userBookshelves[key] = Entry(value: bookshelf, storedAt: now)
    }

    func followPage(kind: FollowListKind, uid: Int, page: Int, pageSize: Int, now: Date = Date()) -> FollowPage? {
        let key = FollowPageKey(kind: kind, uid: uid, page: page, pageSize: pageSize)
        guard let entry = followPages[key], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeFollowPage(
        _ result: FollowPage,
        kind: FollowListKind,
        uid: Int,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) {
        let key = FollowPageKey(kind: kind, uid: uid, page: page, pageSize: pageSize)
        followPages[key] = Entry(value: result, storedAt: now)
    }

    func userFeed(for uid: Int, cursor: String?, page: Int, pageSize: Int, now: Date = Date()) -> DynamicPage? {
        let key = UserFeedKey(uid: uid, cursor: cursor, page: page, pageSize: pageSize)
        guard let entry = userFeeds[key], isFresh(entry.storedAt, now: now) else {
            return nil
        }
        return entry.value
    }

    func storeUserFeed(
        _ result: DynamicPage,
        for uid: Int,
        cursor: String?,
        page: Int,
        pageSize: Int,
        now: Date = Date()
    ) {
        let key = UserFeedKey(uid: uid, cursor: cursor, page: page, pageSize: pageSize)
        userFeeds[key] = Entry(value: result, storedAt: now)
    }

    func invalidateFollowState(for targetUID: Int) {
        userHomePages = userHomePages.filter { $0.key.uid != targetUID }
        followPages.removeAll()
    }
}
