import Foundation

struct DynamicCommentQuery: Hashable, Sendable {
    var dynamicID: Int
    var commentID: Int
    var cursor: String?
    var sort: CommentSort
    var page: Int
    var pageSize: Int

    init(
        dynamicID: Int,
        commentID: Int = 0,
        cursor: String? = nil,
        sort: CommentSort = .latest,
        page: Int = 1,
        pageSize: Int = 20
    ) {
        self.dynamicID = dynamicID
        self.commentID = commentID
        self.cursor = cursor
        self.sort = sort
        self.page = page
        self.pageSize = pageSize
    }
}

struct DynamicCommentPage: Hashable, Sendable {
    let items: [Comment]
    let page: Int
    let hasMore: Bool
    let total: Int?
    let nextCursor: String?
    let rootComment: Comment?

    init(
        items: [Comment],
        page: Int = 1,
        hasMore: Bool = false,
        total: Int? = nil,
        nextCursor: String? = nil,
        rootComment: Comment? = nil
    ) {
        self.items = items
        self.page = page
        self.hasMore = hasMore
        self.total = total
        self.nextCursor = nextCursor
        self.rootComment = rootComment
    }
}

struct DynamicCommentDraft: Hashable, Sendable {
    let dynamicID: Int
    let content: String
    let replyCommentID: Int
    let mentionUIDs: [Int]
    let mediaJSON: String?

    init(
        dynamicID: Int,
        content: String,
        replyCommentID: Int = 0,
        mentionUIDs: [Int] = [],
        mediaJSON: String? = nil
    ) {
        self.dynamicID = dynamicID
        self.content = content
        self.replyCommentID = replyCommentID
        self.mentionUIDs = mentionUIDs
        self.mediaJSON = mediaJSON
    }
}

struct DynamicLikeResult: Hashable, Sendable {
    let liked: Bool
    let likeCount: Int?

    init(liked: Bool, likeCount: Int? = nil) {
        self.liked = liked
        self.likeCount = likeCount
    }
}

struct DynamicFavoriteResult: Hashable, Sendable {
    let favorited: Bool
    let favoriteCount: Int?

    init(favorited: Bool, favoriteCount: Int? = nil) {
        self.favorited = favorited
        self.favoriteCount = favoriteCount
    }
}

extension DynamicItem {
    func copy(
        likeCount: Int? = nil,
        commentCount: Int? = nil,
        favoriteCount: Int? = nil,
        liked: Bool? = nil,
        favorited: Bool? = nil,
        repostCount: Int? = nil,
        poll: DynamicPoll? = nil,
        quoteDynamic: QuoteDynamic? = nil
    ) -> DynamicItem {
        DynamicItem(
            id: id,
            author: author,
            content: content,
            media: media,
            topics: topics,
            bookReference: bookReference,
            eventType: eventType,
            likeCount: likeCount ?? self.likeCount,
            commentCount: commentCount ?? self.commentCount,
            favoriteCount: favoriteCount ?? self.favoriteCount,
            liked: liked ?? self.liked,
            favorited: favorited ?? self.favorited,
            time: time,
            read: read,
            title: title,
            summary: summary,
            feedTimeText: feedTimeText,
            repostCount: repostCount ?? self.repostCount,
            poll: poll ?? self.poll,
            quoteDynamic: quoteDynamic ?? self.quoteDynamic
        )
    }
}
