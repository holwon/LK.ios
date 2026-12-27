import Foundation

enum MessageCategory: String, CaseIterable, Hashable, Sendable, Identifiable {
    case dm
    case reply
    case mention
    case like
    case fan
    case system

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dm: "我的消息"
        case .reply: "回复我的"
        case .mention: "@ 我的"
        case .like: "收到的赞"
        case .fan: "新粉丝"
        case .system: "系统通知"
        }
    }

    var listPath: String? {
        switch self {
        case .dm: nil
        case .reply, .mention: "/api/bff/message-replies-v1"
        case .like: "/api/bff/message-likes-v1"
        case .fan: "/api/bff/message-fans-v1"
        case .system: "/api/bff/message-system-v1"
        }
    }

    var mentionFilter: String? {
        self == .mention ? "mention" : nil
    }
}

enum MessageReadScope: Hashable, Sendable {
    case all
    case category(MessageCategory)

    var queryValue: String {
        switch self {
        case .all: "all"
        case .category: "category"
        }
    }

    var category: MessageCategory? {
        switch self {
        case .all: nil
        case .category(let category): category
        }
    }
}

struct MessageSummary: Hashable, Sendable {
    let unreadCount: Int
    let replyCount: Int
    let mentionCount: Int
    let likeCount: Int
    let fanCount: Int
    let systemCount: Int
    let dmCount: Int

    init(
        unreadCount: Int = 0,
        replyCount: Int = 0,
        mentionCount: Int = 0,
        likeCount: Int = 0,
        fanCount: Int = 0,
        systemCount: Int = 0,
        dmCount: Int = 0
    ) {
        self.unreadCount = max(unreadCount, 0)
        self.replyCount = max(replyCount, 0)
        self.mentionCount = max(mentionCount, 0)
        self.likeCount = max(likeCount, 0)
        self.fanCount = max(fanCount, 0)
        self.systemCount = max(systemCount, 0)
        self.dmCount = max(dmCount, 0)
    }

    static let zero = MessageSummary()

    func unreadCount(for category: MessageCategory) -> Int {
        switch category {
        case .dm: dmCount
        case .reply: replyCount
        case .mention: mentionCount
        case .like: likeCount
        case .fan: fanCount
        case .system: systemCount
        }
    }

    var categoryUnreadTotal: Int {
        replyCount + mentionCount + likeCount + fanCount + systemCount + dmCount
    }

    var totalUnread: Int {
        max(unreadCount, categoryUnreadTotal)
    }

    var hasUnread: Bool {
        totalUnread > 0
    }

    func clearing(_ category: MessageCategory) -> MessageSummary {
        let current = unreadCount(for: category)
        guard current > 0 else {
            return self
        }
        return MessageSummary(
            unreadCount: max(unreadCount - current, 0),
            replyCount: category == .reply ? 0 : replyCount,
            mentionCount: category == .mention ? 0 : mentionCount,
            likeCount: category == .like ? 0 : likeCount,
            fanCount: category == .fan ? 0 : fanCount,
            systemCount: category == .system ? 0 : systemCount,
            dmCount: category == .dm ? 0 : dmCount
        )
    }
}

enum MessageTarget: Hashable, Sendable {
    case bookComment(bookID: Int, volumeID: Int, commentID: Int)
    case ratingComment(bookID: Int, commentID: Int)
    case paragraphComment(bookID: Int, chapterID: Int, paragraphNo: Int)
    case dynamicComment(dynamicID: Int, commentID: Int)
    case user(uid: Int)
    case book(bookID: Int)
    case none
}

struct MessageItem: Identifiable, Hashable, Sendable {
    let id: Int
    let category: MessageCategory
    let title: String
    let content: String
    let quoteText: String?
    let sourceUser: CommentAuthor?
    let sourceName: String?
    let avatarURL: URL?
    let time: Date?
    let unread: Bool
    let target: MessageTarget
    let likeUsers: [CommentAuthor]
    let relatedTitle: String?
    let targetType: String?
    let targetURL: URL?
    let contentTargetURL: URL?
    let quoteTargetURL: URL?
    let relatedTargetURL: URL?
    let rawBookID: Int?
    let rawVolumeID: Int?
    let rawChapterID: Int?
    let rawDynamicID: Int?
    let rawCommentID: Int?
    let rawReplyID: Int?
    let rawRootCommentID: Int?
    let rawParagraphNo: Int?
    let rawParagraphHash: String?
    let rawBodyVersion: Int?
    let messageKind: String?
    let categoryCode: String?

    init(
        id: Int,
        category: MessageCategory,
        title: String,
        content: String,
        quoteText: String? = nil,
        sourceUser: CommentAuthor? = nil,
        sourceName: String? = nil,
        avatarURL: URL? = nil,
        time: Date? = nil,
        unread: Bool = false,
        target: MessageTarget = .none,
        likeUsers: [CommentAuthor] = [],
        relatedTitle: String? = nil,
        targetType: String? = nil,
        targetURL: URL? = nil,
        contentTargetURL: URL? = nil,
        quoteTargetURL: URL? = nil,
        relatedTargetURL: URL? = nil,
        rawBookID: Int? = nil,
        rawVolumeID: Int? = nil,
        rawChapterID: Int? = nil,
        rawDynamicID: Int? = nil,
        rawCommentID: Int? = nil,
        rawReplyID: Int? = nil,
        rawRootCommentID: Int? = nil,
        rawParagraphNo: Int? = nil,
        rawParagraphHash: String? = nil,
        rawBodyVersion: Int? = nil,
        messageKind: String? = nil,
        categoryCode: String? = nil
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.content = content
        self.quoteText = quoteText
        self.sourceUser = sourceUser
        self.sourceName = sourceName
        self.avatarURL = avatarURL
        self.time = time
        self.unread = unread
        self.target = target
        self.likeUsers = likeUsers
        self.relatedTitle = relatedTitle
        self.targetType = targetType
        self.targetURL = targetURL
        self.contentTargetURL = contentTargetURL
        self.quoteTargetURL = quoteTargetURL
        self.relatedTargetURL = relatedTargetURL
        self.rawBookID = rawBookID
        self.rawVolumeID = rawVolumeID
        self.rawChapterID = rawChapterID
        self.rawDynamicID = rawDynamicID
        self.rawCommentID = rawCommentID
        self.rawReplyID = rawReplyID
        self.rawRootCommentID = rawRootCommentID
        self.rawParagraphNo = rawParagraphNo
        self.rawParagraphHash = rawParagraphHash
        self.rawBodyVersion = rawBodyVersion
        self.messageKind = messageKind
        self.categoryCode = categoryCode
    }

    var displaySourceName: String {
        let candidates = [sourceName, sourceUser?.nickname].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let first = candidates.first(where: { !$0.isEmpty }) {
            return first
        }
        return category.displayName
    }

    var sourceCommentID: Int {
        positive(rawReplyID) ?? positive(rawCommentID) ?? 0
    }

    var resolvedRootCommentID: Int {
        positive(rawRootCommentID) ?? positive(rawCommentID) ?? positive(rawReplyID) ?? 0
    }

    var replyToCommentID: Int {
        let source = sourceCommentID
        let root = resolvedRootCommentID
        guard source > 0, source != root else {
            return 0
        }
        return source
    }

    var supportsReply: Bool {
        guard category == .reply || category == .mention else {
            return false
        }
        return hasCommentTarget
    }

    var supportsLike: Bool {
        guard category == .reply || category == .mention || category == .like else {
            return false
        }
        return hasCommentTarget
    }

    private var hasCommentTarget: Bool {
        switch target {
        case .bookComment(_, _, let commentID):
            commentID > 0
        case .ratingComment(_, let commentID):
            commentID > 0
        case .paragraphComment(_, _, _):
            sourceCommentID > 0
        case .dynamicComment(_, let commentID):
            commentID > 0
        case .user, .book, .none:
            false
        }
    }

    var primaryWebURL: URL? {
        targetURL ?? contentTargetURL ?? quoteTargetURL ?? relatedTargetURL
    }

    func markingRead() -> MessageItem {
        guard unread else {
            return self
        }
        return MessageItem(
            id: id,
            category: category,
            title: title,
            content: content,
            quoteText: quoteText,
            sourceUser: sourceUser,
            sourceName: sourceName,
            avatarURL: avatarURL,
            time: time,
            unread: false,
            target: target,
            likeUsers: likeUsers,
            relatedTitle: relatedTitle,
            targetType: targetType,
            targetURL: targetURL,
            contentTargetURL: contentTargetURL,
            quoteTargetURL: quoteTargetURL,
            relatedTargetURL: relatedTargetURL,
            rawBookID: rawBookID,
            rawVolumeID: rawVolumeID,
            rawChapterID: rawChapterID,
            rawDynamicID: rawDynamicID,
            rawCommentID: rawCommentID,
            rawReplyID: rawReplyID,
            rawRootCommentID: rawRootCommentID,
            rawParagraphNo: rawParagraphNo,
            rawParagraphHash: rawParagraphHash,
            rawBodyVersion: rawBodyVersion,
            messageKind: messageKind,
            categoryCode: categoryCode
        )
    }

    private func positive(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }
}

struct MessagePage: Hashable, Sendable {
    let items: [MessageItem]
    let page: Int
    let hasMore: Bool
    let total: Int?

    init(items: [MessageItem], page: Int, hasMore: Bool, total: Int? = nil) {
        self.items = items
        self.page = page
        self.hasMore = hasMore
        self.total = total
    }
}


enum MessageTextSanitizer {
    static func plainText(_ value: String) -> String {
        var text = value.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities: [(String, String)] = [
            ("&nbsp;", " "),
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&#39;", "'"),
            ("&apos;", "'")
        ]
        for (entity, replacement) in entities {
            text = text.replacingOccurrences(of: entity, with: replacement)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
