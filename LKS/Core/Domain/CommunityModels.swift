import Foundation

enum CommentScope: Hashable, Sendable {
    case book
    case volume(volumeID: Int)
    case rating
    case paragraph
    case dynamic
}

enum CommentSort: String, CaseIterable, Hashable, Sendable {
    case hot
    case latest

    var displayName: String {
        switch self {
        case .hot: "热门"
        case .latest: "最新"
        }
    }
}

struct CommentQuery: Hashable, Sendable {
    var scope: CommentScope = .book
    var bookID: Int
    var commentID: Int = 0
    var page: Int = 1
    var pageSize: Int = 20
    var sort: CommentSort = .hot
    var ratingFilter: String = "all"

    init(
        scope: CommentScope = .book,
        bookID: Int,
        commentID: Int = 0,
        page: Int = 1,
        pageSize: Int = 20,
        sort: CommentSort = .hot,
        ratingFilter: String = "all"
    ) {
        self.scope = scope
        self.bookID = bookID
        self.commentID = commentID
        self.page = page
        self.pageSize = pageSize
        self.sort = sort
        self.ratingFilter = ratingFilter
    }
}

enum CommentType: Hashable, Sendable {
    case topic
    case rating
    case unknown(String)
}

struct CommentAuthor: Hashable, Sendable {
    let uid: Int
    let nickname: String
    let avatarURL: URL?
    let levelName: String?
    let level: Int?
    let medals: [String]
    let medalBadges: [MedalBadge]
    let followed: Bool
    let canDM: Bool
    let dmDisabledReason: String?

    init(
        uid: Int,
        nickname: String,
        avatarURL: URL? = nil,
        levelName: String? = nil,
        level: Int? = nil,
        medals: [String] = [],
        medalBadges: [MedalBadge] = [],
        followed: Bool = false,
        canDM: Bool = false,
        dmDisabledReason: String? = nil
    ) {
        self.uid = uid
        self.nickname = nickname
        self.avatarURL = avatarURL
        self.levelName = levelName
        self.level = level
        self.medals = medals
        self.medalBadges = medalBadges
        self.followed = followed
        self.canDM = canDM
        self.dmDisabledReason = dmDisabledReason
    }

    var displayName: String {
        nickname.isEmpty ? "用户 \(uid)" : nickname
    }

    var levelText: String? {
        if let levelName, !levelName.isEmpty {
            return levelName
        }
        if let level {
            return "Lv.\(level)"
        }
        return nil
    }
}

struct CommentMedia: Identifiable, Hashable, Sendable {
    let url: URL
    let width: Int?
    let height: Int?

    var id: String { url.absoluteString }
}

struct Comment: Identifiable, Hashable, Sendable {
    let id: Int
    let rootCommentID: Int
    let replyToCommentID: Int?
    let replyToNickname: String?
    let author: CommentAuthor
    let content: String
    let media: [CommentMedia]
    let publishedAt: Date?
    let likeCount: Int
    let liked: Bool
    let replyCount: Int
    let replies: [Comment]
    let isMine: Bool
    let ratingStars: Int?
    let commentType: CommentType

    init(
        id: Int,
        rootCommentID: Int = 0,
        replyToCommentID: Int? = nil,
        replyToNickname: String? = nil,
        author: CommentAuthor,
        content: String,
        media: [CommentMedia] = [],
        publishedAt: Date? = nil,
        likeCount: Int = 0,
        liked: Bool = false,
        replyCount: Int = 0,
        replies: [Comment] = [],
        isMine: Bool = false,
        ratingStars: Int? = nil,
        commentType: CommentType = .topic
    ) {
        self.id = id
        self.rootCommentID = rootCommentID
        self.replyToCommentID = replyToCommentID
        self.replyToNickname = replyToNickname
        self.author = author
        self.content = content
        self.media = media
        self.publishedAt = publishedAt
        self.likeCount = likeCount
        self.liked = liked
        self.replyCount = replyCount
        self.replies = replies
        self.isMine = isMine
        self.ratingStars = ratingStars
        self.commentType = commentType
    }
}

struct RatingState: Hashable, Sendable {
    let hasRated: Bool
    let ratingStars: Int?
    let commentID: Int?
}

struct RatingSummary: Hashable, Sendable {
    let average: Double?
    let count: Int
    let displayable: Bool
    let status: String?
    let hasRated: Bool
    let myStars: Int?
    let myCommentID: Int?

    static let unavailable = RatingSummary(
        average: nil,
        count: 0,
        displayable: false,
        status: nil,
        hasRated: false,
        myStars: nil,
        myCommentID: nil
    )

    init(
        average: Double?,
        count: Int,
        displayable: Bool,
        status: String?,
        hasRated: Bool = false,
        myStars: Int? = nil,
        myCommentID: Int? = nil
    ) {
        self.average = average
        self.count = count
        self.displayable = displayable
        self.status = status
        self.hasRated = hasRated
        self.myStars = myStars
        self.myCommentID = myCommentID
    }
}

struct CommentPage: Hashable, Sendable {
    let items: [Comment]
    let page: Int
    let hasMore: Bool
    let total: Int?
    let rootComment: Comment?
    let ratingState: RatingState?
    let ratingSummary: RatingSummary?

    init(
        items: [Comment],
        page: Int,
        hasMore: Bool,
        total: Int? = nil,
        rootComment: Comment? = nil,
        ratingState: RatingState? = nil,
        ratingSummary: RatingSummary? = nil
    ) {
        self.items = items
        self.page = page
        self.hasMore = hasMore
        self.total = total
        self.rootComment = rootComment
        self.ratingState = ratingState
        self.ratingSummary = ratingSummary
    }
}

struct CommentEmoji: Hashable, Sendable {
    let id: Int
    let code: String
    let url: URL
    let width: Int?
    let height: Int?

    init(id: Int, code: String, url: URL, width: Int? = nil, height: Int? = nil) {
        self.id = id
        self.code = code
        self.url = url
        self.width = width
        self.height = height
    }
}
