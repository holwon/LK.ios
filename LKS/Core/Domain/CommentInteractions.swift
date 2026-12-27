import Foundation

enum CommentComposerLimits {
    static let maxLength = 2000
    static let maxImageCount = 9
}

struct CommentDraft: Hashable, Sendable {
    var bookID: Int
    var scope: CommentScope
    var content: String
    var rootCommentID: Int
    var replyCommentID: Int
    var mentionUIDs: [Int]
    var mediaJSON: String?
    var ratingStars: Int
    var readDurationSeconds: Int

    init(
        bookID: Int,
        scope: CommentScope = .book,
        content: String,
        rootCommentID: Int = 0,
        replyCommentID: Int = 0,
        mentionUIDs: [Int] = [],
        mediaJSON: String? = nil,
        ratingStars: Int = 0,
        readDurationSeconds: Int = 0
    ) {
        self.bookID = bookID
        self.scope = scope
        self.content = content
        self.rootCommentID = rootCommentID
        self.replyCommentID = replyCommentID
        self.mentionUIDs = mentionUIDs
        self.mediaJSON = mediaJSON
        self.ratingStars = ratingStars
        self.readDurationSeconds = readDurationSeconds
    }
}

struct PublishedComment: Hashable, Sendable {
    let commentID: Int?
    let comment: Comment?

    init(commentID: Int? = nil, comment: Comment? = nil) {
        self.commentID = commentID
        self.comment = comment
    }
}

struct CommentLikeResult: Hashable, Sendable {
    let liked: Bool
    let likeCount: Int?

    init(liked: Bool, likeCount: Int? = nil) {
        self.liked = liked
        self.likeCount = likeCount
    }
}

struct ReplyTarget: Hashable, Sendable {
    let rootCommentID: Int
    let replyToCommentID: Int
    let replyToNickname: String?

    init(rootCommentID: Int, replyToCommentID: Int = 0, replyToNickname: String? = nil) {
        self.rootCommentID = rootCommentID
        self.replyToCommentID = replyToCommentID
        self.replyToNickname = replyToNickname
    }
}

struct CommentComposerState: Identifiable, Hashable, Sendable {
    enum Mode: Hashable, Sendable {
        case newComment
        case reply(ReplyTarget)
    }

    let id = UUID()
    var mode: Mode
    var text: String = ""
    var mentionUIDs: [Int] = []
    var mentions: [ComposerMention] = []
    var mediaJSON: String?
    var attachments: [ComposerImageAttachment] = []
    var isSending = false
    var errorMessage: String?
}

extension Comment {
    func copy(
        likeCount: Int? = nil,
        liked: Bool? = nil,
        replyCount: Int? = nil,
        replies: [Comment]? = nil,
        isMine: Bool? = nil
    ) -> Comment {
        Comment(
            id: id,
            rootCommentID: rootCommentID,
            replyToCommentID: replyToCommentID,
            replyToNickname: replyToNickname,
            author: author,
            content: content,
            media: media,
            publishedAt: publishedAt,
            likeCount: likeCount ?? self.likeCount,
            liked: liked ?? self.liked,
            replyCount: replyCount ?? self.replyCount,
            replies: replies ?? self.replies,
            isMine: isMine ?? self.isMine,
            ratingStars: ratingStars,
            commentType: commentType
        )
    }
}
