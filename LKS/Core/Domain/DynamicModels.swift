import Foundation

enum DynamicFeedTab: String, CaseIterable, Hashable, Sendable {
    case mixed
    case follow

    var title: String {
        switch self {
        case .mixed: "综合"
        case .follow: "关注"
        }
    }
}

struct DynamicUnread: Hashable, Sendable {
    let allUnread: Int
    let followUnread: Int
    let newsUnread: Int
    let storageReady: Bool

    init(
        allUnread: Int = 0,
        followUnread: Int = 0,
        newsUnread: Int = 0,
        storageReady: Bool = false
    ) {
        self.allUnread = allUnread
        self.followUnread = followUnread
        self.newsUnread = newsUnread
        self.storageReady = storageReady
    }

    static let zero = DynamicUnread()

    var hasUnread: Bool {
        allUnread > 0
    }
}

struct DynamicMedia: Identifiable, Hashable, Sendable {
    let url: URL
    let width: Int?
    let height: Int?

    var id: String { url.absoluteString }

    init(url: URL, width: Int? = nil, height: Int? = nil) {
        self.url = url
        self.width = width
        self.height = height
    }
}

struct TopicTag: Identifiable, Hashable, Sendable {
    let id: String
    let name: String

    init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

struct DynamicBookReference: Hashable, Sendable {
    let bookID: Int
    let title: String
    let coverURL: URL?

    init(bookID: Int, title: String, coverURL: URL? = nil) {
        self.bookID = bookID
        self.title = title
        self.coverURL = coverURL
    }
}

struct DynamicItem: Identifiable, Hashable, Sendable {
    let id: Int
    let author: CommentAuthor
    let content: String
    let media: [DynamicMedia]
    let topics: [TopicTag]
    let bookReference: DynamicBookReference?
    let eventType: String
    let likeCount: Int
    let commentCount: Int
    let favoriteCount: Int
    let liked: Bool
    let favorited: Bool
    let time: Date?
    let read: Bool
    let title: String
    let summary: String
    let feedTimeText: String?
    let repostCount: Int
    let poll: DynamicPoll?
    let quoteDynamic: QuoteDynamic?

    init(
        id: Int,
        author: CommentAuthor,
        content: String,
        media: [DynamicMedia] = [],
        topics: [TopicTag] = [],
        bookReference: DynamicBookReference? = nil,
        eventType: String = "",
        likeCount: Int = 0,
        commentCount: Int = 0,
        favoriteCount: Int = 0,
        liked: Bool = false,
        favorited: Bool = false,
        time: Date? = nil,
        read: Bool = false,
        title: String = "",
        summary: String = "",
        feedTimeText: String? = nil,
        repostCount: Int = 0,
        poll: DynamicPoll? = nil,
        quoteDynamic: QuoteDynamic? = nil
    ) {
        self.id = id
        self.author = author
        self.content = content
        self.media = media
        self.topics = topics
        self.bookReference = bookReference
        self.eventType = eventType
        self.likeCount = likeCount
        self.commentCount = commentCount
        self.favoriteCount = favoriteCount
        self.liked = liked
        self.favorited = favorited
        self.time = time
        self.read = read
        self.title = title
        self.summary = summary
        self.feedTimeText = feedTimeText
        self.repostCount = repostCount
        self.poll = poll
        self.quoteDynamic = quoteDynamic
    }
}

struct DynamicPage: Hashable, Sendable {
    let items: [DynamicItem]
    let page: Int
    let hasMore: Bool
    let total: Int?
    let nextCursor: String?

    init(
        items: [DynamicItem],
        page: Int,
        hasMore: Bool,
        total: Int? = nil,
        nextCursor: String? = nil
    ) {
        self.items = items
        self.page = page
        self.hasMore = hasMore
        self.total = total
        self.nextCursor = nextCursor?.isEmpty == true ? nil : nextCursor
    }
}
