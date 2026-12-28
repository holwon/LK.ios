import Foundation

extension FlexibleInt {
    init(_ value: Int?) {
        self.init(anyValue: value)
    }

    private init(anyValue: Int?) {
        if let anyValue {
            self = try! JSONDecoder().decode(FlexibleInt.self, from: Data("\(anyValue)".utf8))
        } else {
            self = try! JSONDecoder().decode(FlexibleInt.self, from: Data("null".utf8))
        }
    }
}

extension FlexibleString {
    init(_ value: String) {
        self.value = value
    }
}

struct LevelInfoDTO: Decodable, Sendable {
    let name: String?
    let level: Int?
    let exp: Int?
    let nextExp: Int?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer() {
            if let int = try? container.decode(Int.self) {
                name = nil
                level = int
                exp = nil
                nextExp = nil
                return
            }
            if let string = try? container.decode(String.self) {
                if let int = Int(string) {
                    name = nil
                    level = int
                } else {
                    name = string
                    level = nil
                }
                exp = nil
                nextExp = nil
                return
            }
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? container.decodeIfPresent(FlexibleString.self, forKey: .name))?.value
        level = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .level))?.value
        exp = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .exp))?.value
        nextExp = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .nextExp))?.value
    }

    private enum CodingKeys: String, CodingKey {
        case name, level, exp, nextExp
    }
}

struct UserProfileObjectDTO: Decodable, Sendable {
    let uid: FlexibleInt?
    let nickname: FlexibleString?
    let avatar: String?
    let avatarUrl: String?
    let level: LevelInfoDTO?
    let levelName: FlexibleString?
    let levelInfo: LevelInfoDTO?
    let medals: [FlexibleTagDTO]?
    let badges: [FlexibleTagDTO]?
    let identityLabels: [FlexibleTagDTO]?
    let signature: FlexibleString?
    let sign: FlexibleString?
    let bio: FlexibleString?
    let intro: FlexibleString?
    let followers: FlexibleInt?
    let fansCount: FlexibleInt?
    let following: FlexibleInt?
    let followingCount: FlexibleInt?
    let publishArticles: FlexibleInt?
    let postCount: FlexibleInt?
    let followed: FlexibleBool?
    let canDm: FlexibleBool?
    let dmDisabledReason: String?
    let coin: FlexibleInt?
    let exp: FlexibleInt?
    let nextExp: FlexibleInt?
    let passer: FlexibleBool?
    let isPasser: FlexibleBool?
    let isBrave: FlexibleBool?

    init(
        uid: FlexibleInt? = nil,
        nickname: FlexibleString? = nil,
        avatar: String? = nil,
        avatarUrl: String? = nil,
        level: LevelInfoDTO? = nil,
        levelName: FlexibleString? = nil,
        levelInfo: LevelInfoDTO? = nil,
        medals: [FlexibleTagDTO]? = nil,
        badges: [FlexibleTagDTO]? = nil,
        identityLabels: [FlexibleTagDTO]? = nil,
        signature: FlexibleString? = nil,
        sign: FlexibleString? = nil,
        bio: FlexibleString? = nil,
        intro: FlexibleString? = nil,
        followers: FlexibleInt? = nil,
        fansCount: FlexibleInt? = nil,
        following: FlexibleInt? = nil,
        followingCount: FlexibleInt? = nil,
        publishArticles: FlexibleInt? = nil,
        postCount: FlexibleInt? = nil,
        followed: FlexibleBool? = nil,
        canDm: FlexibleBool? = nil,
        dmDisabledReason: String? = nil,
        coin: FlexibleInt? = nil,
        exp: FlexibleInt? = nil,
        nextExp: FlexibleInt? = nil,
        passer: FlexibleBool? = nil,
        isPasser: FlexibleBool? = nil,
        isBrave: FlexibleBool? = nil
    ) {
        self.uid = uid
        self.nickname = nickname
        self.avatar = avatar
        self.avatarUrl = avatarUrl
        self.level = level
        self.levelName = levelName
        self.levelInfo = levelInfo
        self.medals = medals
        self.badges = badges
        self.identityLabels = identityLabels
        self.signature = signature
        self.sign = sign
        self.bio = bio
        self.intro = intro
        self.followers = followers
        self.fansCount = fansCount
        self.following = following
        self.followingCount = followingCount
        self.publishArticles = publishArticles
        self.postCount = postCount
        self.followed = followed
        self.canDm = canDm
        self.dmDisabledReason = dmDisabledReason
        self.coin = coin
        self.exp = exp
        self.nextExp = nextExp
        self.passer = passer
        self.isPasser = isPasser
        self.isBrave = isBrave
    }
}

struct UserStatsDTO: Decodable, Sendable {
    let followers: FlexibleInt?
    let followerCount: FlexibleInt?
    let following: FlexibleInt?
    let followingCount: FlexibleInt?
    let publishArticles: FlexibleInt?
    let publishCount: FlexibleInt?
}

struct UserRelationDTO: Decodable, Sendable {
    let followed: FlexibleBool?
    let isSelf: FlexibleBool?
    let canFollow: FlexibleBool?
    let canDm: FlexibleBool?
    let dmDisabledReason: FlexibleString?
    let blocked: FlexibleBool?
}

struct PublicBookshelfModuleDTO: Decodable, Sendable {
    let visible: FlexibleBool?
    let reason: String?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let flag = try? container.decode(FlexibleBool.self) {
            visible = flag
            reason = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        visible = try? container.decodeIfPresent(FlexibleBool.self, forKey: .visible)
        reason = Self.firstNonEmpty([
            (try? container.decodeIfPresent(FlexibleString.self, forKey: .reason))?.value,
            (try? container.decodeIfPresent(FlexibleString.self, forKey: .reasonText))?.value,
            (try? container.decodeIfPresent(FlexibleString.self, forKey: .message))?.value,
            (try? container.decodeIfPresent(FlexibleString.self, forKey: .tip))?.value,
            (try? container.decodeIfPresent(FlexibleString.self, forKey: .notice))?.value
        ])
    }

    private enum CodingKeys: String, CodingKey {
        case visible, reason, reasonText, message, tip, notice
    }

    static func firstNonEmpty(_ values: [String?]) -> String? {
        for value in values {
            if let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        return nil
    }
}

struct UserModulesDTO: Decodable, Sendable {
    let publicBookshelf: PublicBookshelfModuleDTO?
}

struct BookCollectionDTO: Decodable, Sendable {
    let list: [BookDTO]?
    let items: [BookDTO]?
    let cards: [BookDTO]?
    let books: [BookDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?
    let total: FlexibleInt?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let array = try? container.decode([BookDTO].self) {
            self.init(
                list: array, items: nil, cards: nil, books: nil,
                pageInfo: nil, pagination: nil, total: nil, hasNext: nil, hasMore: nil
            )
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            list: try? container.decodeIfPresent([BookDTO].self, forKey: .list),
            items: try? container.decodeIfPresent([BookDTO].self, forKey: .items),
            cards: try? container.decodeIfPresent([BookDTO].self, forKey: .cards),
            books: try? container.decodeIfPresent([BookDTO].self, forKey: .books),
            pageInfo: try? container.decodeIfPresent(PageInfoDTO.self, forKey: .pageInfo),
            pagination: try? container.decodeIfPresent(PaginationDTO.self, forKey: .pagination),
            total: try? container.decodeIfPresent(FlexibleInt.self, forKey: .total),
            hasNext: try? container.decodeIfPresent(FlexibleBool.self, forKey: .hasNext),
            hasMore: try? container.decodeIfPresent(FlexibleBool.self, forKey: .hasMore)
        )
    }

    init(
        list: [BookDTO]?,
        items: [BookDTO]?,
        cards: [BookDTO]?,
        books: [BookDTO]?,
        pageInfo: PageInfoDTO?,
        pagination: PaginationDTO?,
        total: FlexibleInt?,
        hasNext: FlexibleBool?,
        hasMore: FlexibleBool?
    ) {
        self.list = list
        self.items = items
        self.cards = cards
        self.books = books
        self.pageInfo = pageInfo
        self.pagination = pagination
        self.total = total
        self.hasNext = hasNext
        self.hasMore = hasMore
    }

    private enum CodingKeys: String, CodingKey {
        case list, items, cards, books, pageInfo, pagination, total, hasNext, hasMore
    }

    var rawBooks: [BookDTO] {
        list ?? items ?? cards ?? books ?? []
    }
}

struct UserPublishDTO: Decodable, Sendable {
    let books: BookCollectionDTO?
}

struct UserPrivacyDTO: Decodable, Sendable {
    let bookshelfVisible: FlexibleBool?
    let publishedBooksVisible: FlexibleBool?
    let dynamicVisible: FlexibleBool?
}

struct PublicUserHomeDTO: Decodable, Sendable {
    let profile: UserProfileObjectDTO?
    let user: UserProfileObjectDTO?
    let stats: UserStatsDTO?
    let relation: UserRelationDTO?
    let followed: FlexibleBool?
    let isSelf: FlexibleBool?
    let canFollow: FlexibleBool?
    let canDm: FlexibleBool?
    let dmDisabledReason: FlexibleString?
    let blocked: FlexibleBool?
    let publish: UserPublishDTO?
    let books: BookCollectionDTO?
    let modules: UserModulesDTO?
    let publicBookshelf: PublicBookshelfModuleDTO?
    let privacy: UserPrivacyDTO?
}

struct PublicBookshelfPrivacyDTO: Decodable, Sendable {
    let bookshelfVisible: FlexibleBool?
    let reasonCode: String?
    let reason: FlexibleString?
    let message: FlexibleString?
}

struct PublicBookshelfDTO: Decodable, Sendable {
    let visible: FlexibleBool?
    let reason: FlexibleString?
    let reasonText: FlexibleString?
    let reasonCode: FlexibleString?
    let message: FlexibleString?
    let tip: FlexibleString?
    let notice: FlexibleString?
    let privacy: PublicBookshelfPrivacyDTO?
    let list: [BookDTO]?
    let items: [BookDTO]?
    let cards: [BookDTO]?
    let books: [BookDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?
    let total: FlexibleInt?
    let count: FlexibleInt?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?
}

struct FollowUserDTO: Decodable, Sendable {
    let uid: FlexibleInt?
    let id: FlexibleInt?
    let nickname: FlexibleString?
    let avatar: String?
    let avatarUrl: String?
    let level: LevelInfoDTO?
    let levelName: FlexibleString?
    let levelInfo: LevelInfoDTO?
    let medals: [FlexibleTagDTO]?
    let signature: FlexibleString?
    let sign: FlexibleString?
    let bio: FlexibleString?
    let followed: FlexibleBool?
    let canDm: FlexibleBool?
    let dmDisabledReason: String?
    let user: UserProfileObjectDTO?
    let relation: UserRelationDTO?
}

struct FollowListDTO: Decodable, Sendable {
    let list: [FollowUserDTO]?
    let items: [FollowUserDTO]?
    let users: [FollowUserDTO]?
    let followers: [FollowUserDTO]?
    let following: [FollowUserDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?
    let total: FlexibleInt?
    let count: FlexibleInt?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?
}

struct ToggleUserFollowDTO: Decodable, Sendable {
    let followed: FlexibleBool?
    let isFollowed: FlexibleBool?
    let relation: UserRelationDTO?
    let followerCount: FlexibleInt?
    let followers: FlexibleInt?
    let stats: UserStatsDTO?
}

struct MyProfileDTO: Decodable, Sendable {
    let profile: UserProfileObjectDTO?
    let user: UserProfileObjectDTO?
    let stats: UserStatsDTO?
    private let inline: UserProfileObjectDTO

    var resolved: UserProfileObjectDTO? {
        if let profile {
            return profile
        }
        if let user {
            return user
        }
        if inline.uid != nil || inline.nickname != nil {
            return inline
        }
        return nil
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profile = try? container.decodeIfPresent(UserProfileObjectDTO.self, forKey: .profile)
        user = try? container.decodeIfPresent(UserProfileObjectDTO.self, forKey: .user)
        stats = try? container.decodeIfPresent(UserStatsDTO.self, forKey: .stats)
        inline = (try? UserProfileObjectDTO(from: decoder)) ?? UserProfileObjectDTO()
    }

    private enum CodingKeys: String, CodingKey {
        case profile, user, stats
    }
}

enum UserMappers {
    static func url(_ string: String?) -> URL? {
        CommunityMappers.url(string)
    }

    static func publicUser(
        from dto: UserProfileObjectDTO?,
        stats: UserStatsDTO?,
        fallbackUID: Int = 0
    ) -> PublicUser {
        let levelName = dto?.level?.name
            ?? dto?.levelInfo?.name
            ?? dto?.levelName?.value
        let level = dto?.level?.level
            ?? dto?.levelInfo?.level
        let rawMedals = (dto?.medals ?? dto?.badges ?? []) + (dto?.identityLabels ?? [])
        return PublicUser(
            uid: dto?.uid?.value ?? fallbackUID,
            nickname: dto?.nickname?.value ?? "",
            avatarURL: url(dto?.avatar ?? dto?.avatarUrl),
            levelName: levelName?.isEmpty == true ? nil : levelName,
            level: level,
            signature: (dto?.signature?.value ?? dto?.sign?.value ?? dto?.bio?.value ?? dto?.intro?.value) ?? "",
            badges: badges(rawMedals),
            medalBadges: medalBadges(rawMedals),
            followerCount: stats?.followers?.value
                ?? stats?.followerCount?.value
                ?? dto?.followers?.value
                ?? dto?.fansCount?.value
                ?? 0,
            followingCount: stats?.following?.value
                ?? stats?.followingCount?.value
                ?? dto?.following?.value
                ?? dto?.followingCount?.value
                ?? 0,
            publishArticleCount: stats?.publishArticles?.value
                ?? stats?.publishCount?.value
                ?? dto?.publishArticles?.value
                ?? dto?.postCount?.value
                ?? 0,
            coinBalance: dto?.coin?.value,
            exp: dto?.exp?.value ?? dto?.level?.exp ?? dto?.levelInfo?.exp,
            nextExp: dto?.nextExp?.value ?? dto?.level?.nextExp ?? dto?.levelInfo?.nextExp,
            isBrave: dto?.passer?.value ?? dto?.isPasser?.value ?? dto?.isBrave?.value ?? false
        )
    }

    static func relation(
        _ dto: UserRelationDTO?,
        topFollowed: FlexibleBool? = nil,
        topIsSelf: FlexibleBool? = nil,
        topCanFollow: FlexibleBool? = nil,
        topCanDM: FlexibleBool? = nil,
        topDMDisabledReason: FlexibleString? = nil,
        topBlocked: FlexibleBool? = nil,
        targetUID: Int,
        viewerUID: Int? = nil
    ) -> PublicUserRelation {
        let isSelf = dto?.isSelf?.value ?? topIsSelf?.value ?? (viewerUID != nil && viewerUID == targetUID)
        return PublicUserRelation(
            followed: dto?.followed?.value ?? topFollowed?.value ?? false,
            isSelf: isSelf,
            canFollow: dto?.canFollow?.value ?? topCanFollow?.value ?? !isSelf,
            canDM: dto?.canDm?.value ?? topCanDM?.value ?? false,
            dmDisabledReason: dto?.dmDisabledReason?.value ?? topDMDisabledReason?.value,
            blocked: dto?.blocked?.value ?? topBlocked?.value ?? false
        )
    }

    static func publicUserPage(
        _ dto: PublicUserHomeDTO,
        requestedPage: Int,
        requestedPageSize: Int,
        viewerUID: Int? = nil
    ) -> PublicUserPage {
        let profileDTO = dto.profile ?? dto.user
        let uid = profileDTO?.uid?.value ?? 0
        let user = publicUser(from: profileDTO, stats: dto.stats, fallbackUID: uid)
        let relation = relation(
            dto.relation,
            topFollowed: dto.followed,
            topIsSelf: dto.isSelf,
            topCanFollow: dto.canFollow,
            topCanDM: dto.canDm,
            topDMDisabledReason: dto.dmDisabledReason,
            topBlocked: dto.blocked,
            targetUID: uid,
            viewerUID: viewerUID
        )
        let booksDTO = dto.publish?.books ?? dto.books
        let rawBooks = booksDTO?.rawBooks ?? []
        let mappedBooks = rawBooks.map { BFFMappers.book($0) }.filter { $0.id > 0 }
        let booksPage = uiPageFromServer(cur: booksDTO?.pageInfo?.cur ?? booksDTO?.pagination?.page, requestedPage: requestedPage)
        let booksSize = booksDTO?.pageInfo?.size ?? booksDTO?.pagination?.pageSize ?? requestedPageSize
        let booksTotal = booksDTO?.pageInfo?.count ?? booksDTO?.pagination?.total ?? booksDTO?.total?.value
        let booksHasMore = hasMore(
            hasNext: booksDTO?.pageInfo?.hasNext ?? booksDTO?.hasNext,
            hasMore: booksDTO?.hasMore,
            uiPage: booksPage,
            pageCount: booksDTO?.pagination?.pageCount,
            total: booksTotal,
            pageSize: booksSize,
            itemCount: mappedBooks.count
        )
        let moduleBookshelf = dto.modules?.publicBookshelf ?? dto.publicBookshelf
        let summary: PublicBookshelfSummary?
        if let moduleBookshelf {
            summary = PublicBookshelfSummary(visible: moduleBookshelf.visible?.value ?? true, reason: moduleBookshelf.reason)
        } else if let visible = dto.privacy?.bookshelfVisible?.value {
            summary = PublicBookshelfSummary(visible: visible, reason: nil)
        } else {
            summary = nil
        }
        return PublicUserPage(
            user: user,
            relation: relation,
            books: mappedBooks,
            booksPage: booksPage,
            booksHasMore: booksHasMore,
            booksTotal: booksTotal,
            bookshelfSummary: summary
        )
    }

    static func bookshelfPage(
        _ dto: PublicBookshelfDTO,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> PublicBookshelfPage {
        let visible = dto.visible?.value
            ?? dto.privacy?.bookshelfVisible?.value
            ?? true
        let reason = PublicBookshelfModuleDTO.firstNonEmpty([
            dto.reason?.value,
            dto.reasonText?.value,
            dto.message?.value,
            dto.tip?.value,
            dto.notice?.value,
            dto.privacy?.reason?.value,
            dto.privacy?.message?.value,
            siteReasonText(for: dto.reasonCode?.value ?? dto.privacy?.reasonCode)
        ])
        let rawBooks = visible ? (dto.list ?? dto.items ?? dto.cards ?? dto.books ?? []) : []
        let books = rawBooks.map { BFFMappers.book($0) }.filter { $0.id > 0 }
        let uiPage = uiPageFromServer(cur: dto.pageInfo?.cur ?? dto.pagination?.page, requestedPage: requestedPage)
        let pageSize = dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let total = dto.pageInfo?.count ?? dto.pagination?.total ?? dto.total?.value ?? dto.count?.value
        let hasMore = visible && Self.hasMore(
            hasNext: dto.pageInfo?.hasNext ?? dto.hasNext,
            hasMore: dto.hasMore,
            uiPage: uiPage,
            pageCount: dto.pagination?.pageCount,
            total: total,
            pageSize: pageSize,
            itemCount: books.count
        )
        return PublicBookshelfPage(
            visible: visible,
            reason: reason,
            books: books,
            page: uiPage,
            hasMore: hasMore,
            total: total
        )
    }

    static func followPage(
        _ dto: FollowListDTO,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> FollowPage {
        let raw = dto.list ?? dto.items ?? dto.users ?? dto.followers ?? dto.following ?? []
        let users = raw.compactMap(followUser).filter { $0.uid > 0 }
        let cur = dto.pageInfo?.cur ?? dto.pagination?.page
        let uiPage = max(cur ?? requestedPage, 1)
        let pageSize = dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let total = dto.pageInfo?.count ?? dto.pagination?.total ?? dto.total?.value ?? dto.count?.value
        let hasMore = Self.hasMore(
            hasNext: dto.pageInfo?.hasNext ?? dto.hasNext,
            hasMore: dto.hasMore,
            uiPage: uiPage,
            pageCount: dto.pagination?.pageCount,
            total: total,
            pageSize: pageSize,
            itemCount: users.count
        )
        return FollowPage(users: users, page: uiPage, hasMore: hasMore, total: total)
    }

    static func followUser(_ dto: FollowUserDTO) -> FollowUser {
        let userDTO = dto.user
        let uid = dto.uid?.value ?? userDTO?.uid?.value ?? dto.id?.value ?? 0
        guard uid > 0 else {
            return FollowUser(uid: 0, nickname: "")
        }
        let medals = badges(dto.medals ?? userDTO?.medals)
        let levelDTO = dto.level ?? dto.levelInfo ?? userDTO?.level ?? userDTO?.levelInfo
        let levelName = levelDTO?.name ?? dto.levelName?.value ?? userDTO?.levelName?.value
        let followed = dto.followed?.value
            ?? dto.relation?.followed?.value
            ?? userDTO?.followed?.value
            ?? false
        return FollowUser(
            uid: uid,
            nickname: dto.nickname?.value ?? userDTO?.nickname?.value ?? "",
            avatarURL: url(dto.avatar ?? dto.avatarUrl ?? userDTO?.avatar ?? userDTO?.avatarUrl),
            levelName: levelName?.isEmpty == true ? nil : levelName,
            level: levelDTO?.level,
            signature: (
                dto.signature?.value
                    ?? dto.sign?.value
                    ?? dto.bio?.value
                    ?? userDTO?.signature?.value
                    ?? userDTO?.sign?.value
                    ?? userDTO?.bio?.value
            ) ?? "",
            medals: medals,
            followed: followed,
            canDM: dto.canDm?.value ?? dto.relation?.canDm?.value ?? userDTO?.canDm?.value ?? false,
            dmDisabledReason: dto.dmDisabledReason ?? dto.relation?.dmDisabledReason?.value ?? userDTO?.dmDisabledReason
        )
    }

    static func myProfile(_ dto: MyProfileDTO) -> PublicUser {
        publicUser(from: dto.resolved, stats: dto.stats)
    }

    static func toggleFollowResult(_ dto: ToggleUserFollowDTO, requestedFollow: Bool) -> UserFollowResult {
        UserFollowResult(
            followed: dto.followed?.value
                ?? dto.isFollowed?.value
                ?? dto.relation?.followed?.value
                ?? requestedFollow,
            followerCount: dto.followerCount?.value
                ?? dto.followers?.value
                ?? dto.stats?.followers?.value
                ?? dto.stats?.followerCount?.value
        )
    }

    static func uiPageFromServer(cur: Int?, requestedPage: Int) -> Int {
        max(cur ?? requestedPage, 1)
    }

    static func hasMore(
        hasNext: FlexibleBool?,
        hasMore: FlexibleBool?,
        uiPage: Int,
        pageCount: Int?,
        total: Int?,
        pageSize: Int,
        itemCount: Int
    ) -> Bool {
        if let value = hasNext?.value {
            return value
        }
        if let value = hasMore?.value {
            return value
        }
        if let pageCount {
            return uiPage < pageCount
        }
        if let total, total >= 0, pageSize > 0 {
            if itemCount == 0 {
                return false
            }
            return uiPage * pageSize < total
        }
        return itemCount > 0 && itemCount >= pageSize
    }

    private static func siteReasonText(for code: String?) -> String? {
        switch code {
        case "private", "private_bookshelf", "not_public":
            return "对方未公开书架"
        case "self_only", "only_self":
            return "仅自己可见"
        case "not_visible", "hidden":
            return "对方设置了书架不可见"
        default:
            return nil
        }
    }

    private static func badges(_ raw: [FlexibleTagDTO]?) -> [String] {
        let tags = raw ?? []
        let hasEquippedFlags = tags.contains { $0.equipped != nil }
        let visible = hasEquippedFlags ? tags.filter { $0.equipped?.value == true } : tags
        var seen = Set<String>()
        var result: [String] = []
        for tag in visible {
            guard let name = tag.name, !name.isEmpty, seen.insert(name).inserted else {
                continue
            }
            result.append(name)
        }
        return result
    }

    static func medalBadges(from raw: [FlexibleTagDTO]?) -> [MedalBadge] {
        medalBadges(raw)
    }

    private static func medalBadges(_ raw: [FlexibleTagDTO]?) -> [MedalBadge] {
        let tags = raw ?? []
        let hasEquippedFlags = tags.contains { $0.equipped != nil }
        let visible = hasEquippedFlags ? tags.filter { $0.equipped?.value == true } : tags
        var seen = Set<String>()
        var result: [MedalBadge] = []
        for tag in visible {
            guard let name = tag.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty,
                  seen.insert(name).inserted
            else {
                continue
            }
            result.append(MedalBadge(name: name, imageURL: url(tag.image)))
        }
        return result
    }
}
