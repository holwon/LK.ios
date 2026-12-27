import Foundation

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
        read: Bool = false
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
