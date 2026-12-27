import Foundation

struct ParagraphCommentLocator: Hashable, Sendable {
    let bookID: Int
    let chapterID: Int
    let bodyVersion: Int
    let paragraphNo: Int
    let paragraphHash: String
}

struct ParagraphCommentQuery: Hashable, Sendable {
    let locator: ParagraphCommentLocator
    var page: Int
    var pageSize: Int

    init(locator: ParagraphCommentLocator, page: Int = 1, pageSize: Int = 20) {
        self.locator = locator
        self.page = page
        self.pageSize = pageSize
    }
}

struct ParagraphCommentReplyQuery: Hashable, Sendable {
    let locator: ParagraphCommentLocator
    let commentID: Int
    var page: Int
    var pageSize: Int

    init(locator: ParagraphCommentLocator, commentID: Int, page: Int = 1, pageSize: Int = 50) {
        self.locator = locator
        self.commentID = commentID
        self.page = page
        self.pageSize = pageSize
    }
}

struct ParagraphCommentDraft: Hashable, Sendable {
    var locator: ParagraphCommentLocator
    var excerpt: String
    var content: String
    var mentionUIDs: [Int]

    init(
        locator: ParagraphCommentLocator,
        excerpt: String,
        content: String,
        mentionUIDs: [Int] = []
    ) {
        self.locator = locator
        self.excerpt = excerpt
        self.content = content
        self.mentionUIDs = mentionUIDs
    }
}

struct ParagraphCommentReplyDraft: Hashable, Sendable {
    var locator: ParagraphCommentLocator
    var rootCommentID: Int
    var replyToCommentID: Int
    var content: String
    var mentionUIDs: [Int]

    init(
        locator: ParagraphCommentLocator,
        rootCommentID: Int,
        replyToCommentID: Int = 0,
        content: String,
        mentionUIDs: [Int] = []
    ) {
        self.locator = locator
        self.rootCommentID = rootCommentID
        self.replyToCommentID = replyToCommentID
        self.content = content
        self.mentionUIDs = mentionUIDs
    }
}

struct ParagraphCommentVote: Hashable, Sendable {
    var locator: ParagraphCommentLocator
    var commentID: Int
    var like: Bool
    var replyToCommentID: Int

    init(
        locator: ParagraphCommentLocator,
        commentID: Int,
        like: Bool,
        replyToCommentID: Int = 0
    ) {
        self.locator = locator
        self.commentID = commentID
        self.like = like
        self.replyToCommentID = replyToCommentID
    }
}

struct ParagraphCommentDeleteRequest: Hashable, Sendable {
    var locator: ParagraphCommentLocator
    var commentID: Int
    var replyToCommentID: Int

    init(
        locator: ParagraphCommentLocator,
        commentID: Int,
        replyToCommentID: Int = 0
    ) {
        self.locator = locator
        self.commentID = commentID
        self.replyToCommentID = replyToCommentID
    }
}

struct ParagraphCommentPage: Hashable, Sendable {
    let items: [Comment]
    let page: Int
    let hasMore: Bool
    let total: Int?
    let commentCount: Int?

    init(
        items: [Comment],
        page: Int,
        hasMore: Bool,
        total: Int? = nil,
        commentCount: Int? = nil
    ) {
        self.items = items
        self.page = page
        self.hasMore = hasMore
        self.total = total
        self.commentCount = commentCount
    }
}

struct ParagraphCommentTarget: Identifiable, Hashable, Sendable {
    let locator: ParagraphCommentLocator
    let volumeID: Int
    let excerpt: String
    let initialCount: Int

    var id: String { "\(locator.chapterID)-\(locator.paragraphNo)" }

    init(
        locator: ParagraphCommentLocator,
        volumeID: Int,
        excerpt: String,
        initialCount: Int
    ) {
        self.locator = locator
        self.volumeID = volumeID
        self.excerpt = excerpt
        self.initialCount = initialCount
    }
}
