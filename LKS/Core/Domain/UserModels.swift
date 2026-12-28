import Foundation

enum FollowListKind: String, Hashable, Sendable {
    case following
    case followers
}

struct PublicUser: Hashable, Sendable {
    let uid: Int
    let nickname: String
    let avatarURL: URL?
    let levelName: String?
    let level: Int?
    let signature: String
    let badges: [String]
    let medalBadges: [MedalBadge]
    let followerCount: Int
    let followingCount: Int
    let publishArticleCount: Int
    let coinBalance: Int?
    let exp: Int?
    let nextExp: Int?
    let isBrave: Bool

    init(
        uid: Int,
        nickname: String,
        avatarURL: URL? = nil,
        levelName: String? = nil,
        level: Int? = nil,
        signature: String = "",
        badges: [String] = [],
        medalBadges: [MedalBadge] = [],
        followerCount: Int = 0,
        followingCount: Int = 0,
        publishArticleCount: Int = 0,
        coinBalance: Int? = nil,
        exp: Int? = nil,
        nextExp: Int? = nil,
        isBrave: Bool = false
    ) {
        self.uid = uid
        self.nickname = nickname
        self.avatarURL = avatarURL
        self.levelName = levelName
        self.level = level
        self.signature = signature
        self.badges = badges
        self.medalBadges = medalBadges
        self.followerCount = followerCount
        self.followingCount = followingCount
        self.publishArticleCount = publishArticleCount
        self.coinBalance = coinBalance
        self.exp = exp
        self.nextExp = nextExp
        self.isBrave = isBrave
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

struct AccountLevel: Equatable, Sendable {
    static let names = ["平民", "骑士", "勋爵", "子爵", "伯爵", "侯爵", "公爵", "王爵", "皇帝"]
    static let thresholds = [0, 251, 1001, 2001, 4501, 8001, 12501, 18001, 50001]

    let exp: Int
    let nextExp: Int?
    let name: String?

    init?(exp: Int?, nextExp: Int? = nil, name: String? = nil) {
        guard let exp else {
            return nil
        }
        self.exp = max(0, exp)
        self.nextExp = nextExp
        self.name = name
    }

    var index: Int {
        var current = 0
        while current < Self.thresholds.count - 1, exp >= Self.thresholds[current + 1] {
            current += 1
        }
        return current
    }

    var currentName: String {
        if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        return Self.names[index]
    }

    var nextLevelName: String? {
        let nextIndex = index + 1
        guard nextIndex < Self.names.count else {
            return nil
        }
        return Self.names[nextIndex]
    }

    var nextThreshold: Int? {
        let nextIndex = index + 1
        guard nextIndex < Self.thresholds.count else {
            return nil
        }
        return nextExp ?? Self.thresholds[nextIndex]
    }

    var pointsToNextLevel: Int? {
        nextThreshold.map { max(0, $0 - exp) }
    }

    var nextLevelHint: String? {
        guard let nextLevelName, let pointsToNextLevel else {
            return nil
        }
        return "距\(nextLevelName)还差 \(pointsToNextLevel) 积分"
    }

    var progressFraction: Double {
        let lastIndex = Self.thresholds.count - 1
        guard index < lastIndex else {
            return 1
        }
        let lower = Self.thresholds[index]
        let upper = Self.thresholds[index + 1]
        let within = upper > lower ? Double(exp - lower) / Double(upper - lower) : 1
        let clamped = min(max(within, 0), 1)
        return (Double(index) + clamped) / Double(lastIndex)
    }
}

struct PublicUserRelation: Hashable, Sendable {
    let followed: Bool
    let isSelf: Bool
    let canFollow: Bool
    let canDM: Bool
    let dmDisabledReason: String?
    let blocked: Bool

    init(
        followed: Bool = false,
        isSelf: Bool = false,
        canFollow: Bool = true,
        canDM: Bool = false,
        dmDisabledReason: String? = nil,
        blocked: Bool = false
    ) {
        self.followed = followed
        self.isSelf = isSelf
        self.canFollow = canFollow
        self.canDM = canDM
        self.dmDisabledReason = dmDisabledReason?.isEmpty == true ? nil : dmDisabledReason
        self.blocked = blocked
    }

    func withFollowed(_ newFollowed: Bool) -> PublicUserRelation {
        PublicUserRelation(
            followed: newFollowed,
            isSelf: isSelf,
            canFollow: canFollow,
            canDM: canDM,
            dmDisabledReason: dmDisabledReason,
            blocked: blocked
        )
    }
}

struct FollowUser: Identifiable, Hashable, Sendable {
    var id: Int { uid }

    let uid: Int
    let nickname: String
    let avatarURL: URL?
    let levelName: String?
    let level: Int?
    let signature: String
    let medals: [String]
    let followed: Bool
    let canDM: Bool
    let dmDisabledReason: String?

    init(
        uid: Int,
        nickname: String,
        avatarURL: URL? = nil,
        levelName: String? = nil,
        level: Int? = nil,
        signature: String = "",
        medals: [String] = [],
        followed: Bool = false,
        canDM: Bool = false,
        dmDisabledReason: String? = nil
    ) {
        self.uid = uid
        self.nickname = nickname
        self.avatarURL = avatarURL
        self.levelName = levelName
        self.level = level
        self.signature = signature
        self.medals = medals
        self.followed = followed
        self.canDM = canDM
        self.dmDisabledReason = dmDisabledReason?.isEmpty == true ? nil : dmDisabledReason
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

    func withFollowed(_ newFollowed: Bool) -> FollowUser {
        FollowUser(
            uid: uid,
            nickname: nickname,
            avatarURL: avatarURL,
            levelName: levelName,
            level: level,
            signature: signature,
            medals: medals,
            followed: newFollowed,
            canDM: canDM,
            dmDisabledReason: dmDisabledReason
        )
    }
}

struct FollowPage: Hashable, Sendable {
    let users: [FollowUser]
    let page: Int
    let hasMore: Bool
    let total: Int?

    init(users: [FollowUser], page: Int, hasMore: Bool, total: Int? = nil) {
        self.users = users
        self.page = page
        self.hasMore = hasMore
        self.total = total
    }
}

struct PublicBookshelfSummary: Hashable, Sendable {
    let visible: Bool
    let reason: String?
}

struct PublicBookshelfPage: Hashable, Sendable {
    let visible: Bool
    let reason: String?
    let books: [Book]
    let page: Int
    let hasMore: Bool
    let total: Int?

    init(
        visible: Bool,
        reason: String? = nil,
        books: [Book],
        page: Int,
        hasMore: Bool,
        total: Int? = nil
    ) {
        self.visible = visible
        self.reason = reason?.isEmpty == true ? nil : reason
        self.books = visible ? books : []
        self.page = page
        self.hasMore = visible && hasMore
        self.total = total
    }
}

struct PublicUserPage: Hashable, Sendable {
    let user: PublicUser
    let relation: PublicUserRelation
    let books: [Book]
    let booksPage: Int
    let booksHasMore: Bool
    let booksTotal: Int?
    let bookshelfSummary: PublicBookshelfSummary?

    init(
        user: PublicUser,
        relation: PublicUserRelation,
        books: [Book],
        booksPage: Int,
        booksHasMore: Bool,
        booksTotal: Int? = nil,
        bookshelfSummary: PublicBookshelfSummary? = nil
    ) {
        self.user = user
        self.relation = relation
        self.books = books
        self.booksPage = booksPage
        self.booksHasMore = booksHasMore
        self.booksTotal = booksTotal
        self.bookshelfSummary = bookshelfSummary
    }
}

struct UserFollowResult: Hashable, Sendable {
    let followed: Bool
    let followerCount: Int?
}

extension UserProfile {
    func merging(_ user: PublicUser) -> UserProfile {
        var profile = self
        let nickname = user.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !nickname.isEmpty {
            profile.nickname = nickname
        }
        if let avatarURL = user.avatarURL {
            profile.avatarURL = avatarURL
        }
        if let coinBalance = user.coinBalance {
            profile.coinBalance = coinBalance
        }
        if !user.signature.isEmpty {
            profile.signature = user.signature
        }
        if let levelName = user.levelName, !levelName.isEmpty {
            profile.levelName = levelName
        }
        if let level = user.level {
            profile.level = level
        }
        if let exp = user.exp {
            profile.exp = exp
        }
        if let nextExp = user.nextExp {
            profile.nextExp = nextExp
        }
        profile.isBrave = user.isBrave
        profile.medalBadges = user.medalBadges
        return profile
    }
}
