import Foundation

struct FlexibleDate: Decodable, Sendable {
    let date: Date?
    let rawText: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            date = nil
            rawText = nil
            return
        }
        if let value = try? container.decode(Double.self) {
            date = Self.date(fromNumber: value)
            rawText = nil
            return
        }
        if let value = try? container.decode(Int.self) {
            date = Self.date(fromNumber: Double(value))
            rawText = nil
            return
        }
        if let value = try? container.decode(String.self) {
            date = Self.date(fromString: value)
            rawText = value
            return
        }
        date = nil
        rawText = nil
    }

    static func date(fromNumber value: Double) -> Date? {
        guard value > 0 else { return nil }
        let seconds = value > 10_000_000_000 ? value / 1000 : value
        return Date(timeIntervalSince1970: seconds)
    }

    static func date(fromString string: String) -> Date? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let number = Double(trimmed) {
            return date(fromNumber: number)
        }
        if let iso = ISO8601DateFormatter().date(from: trimmed) {
            return iso
        }
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) {
                return date
            }
        }
        return nil
    }
}

struct FlexibleObject<Value: Decodable & Sendable>: Decodable, Sendable {
    let value: Value?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = nil
            return
        }
        if let single = try? container.decode(Value.self) {
            value = single
            return
        }
        if let list = try? container.decode([Value].self) {
            value = list.first
            return
        }
        value = nil
    }
}

struct FlexibleTagDTO: Decodable, Sendable {
    let name: String?
    let image: String?
    let equipped: FlexibleBool?

    private enum CodingKeys: String, CodingKey {
        case name, tagName, label, title
        case image, img, icon, iconUrl, icon_url, imageUrl, image_url
        case equipped, equip, isEquipped
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer() {
            if let value = try? container.decode(String.self) {
                name = value
                image = nil
                equipped = nil
                return
            }
            if let value = try? container.decode(Int.self) {
                name = String(value)
                image = nil
                equipped = nil
                return
            }
        }
        if let container = try? decoder.container(keyedBy: CodingKeys.self) {
            name = (try? container.decodeIfPresent(String.self, forKey: .name))
                ?? (try? container.decodeIfPresent(String.self, forKey: .tagName))
                ?? (try? container.decodeIfPresent(String.self, forKey: .label))
                ?? (try? container.decodeIfPresent(String.self, forKey: .title))
            var resolvedImage: String?
            resolvedImage = try? container.decodeIfPresent(String.self, forKey: .image)
            if resolvedImage == nil {
                resolvedImage = try? container.decodeIfPresent(String.self, forKey: .img)
            }
            if resolvedImage == nil {
                resolvedImage = try? container.decodeIfPresent(String.self, forKey: .icon)
            }
            if resolvedImage == nil {
                resolvedImage = try? container.decodeIfPresent(String.self, forKey: .iconUrl)
            }
            if resolvedImage == nil {
                resolvedImage = try? container.decodeIfPresent(String.self, forKey: .icon_url)
            }
            if resolvedImage == nil {
                resolvedImage = try? container.decodeIfPresent(String.self, forKey: .imageUrl)
            }
            if resolvedImage == nil {
                resolvedImage = try? container.decodeIfPresent(String.self, forKey: .image_url)
            }
            image = resolvedImage
            equipped = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .equipped))
                ?? (try? container.decodeIfPresent(FlexibleBool.self, forKey: .equip))
                ?? (try? container.decodeIfPresent(FlexibleBool.self, forKey: .isEquipped))
            return
        }
        name = nil
        image = nil
        equipped = nil
    }
}

struct CommentAuthorLevelDTO: Decodable, Sendable {
    let name: FlexibleString?
    let level: Int?
}

struct CommentAuthorDTO: Decodable, Sendable {
    let uid: Int?
    let nickname: FlexibleString?
    let avatar: String?
    let level: CommentAuthorLevelDTO?
    let medals: [FlexibleTagDTO]?
    let medalList: [FlexibleTagDTO]?
    let followed: FlexibleBool?
    let canDm: FlexibleBool?
    let dmDisabledReason: String?
}

struct CommentReplyToDTO: Decodable, Sendable {
    let commentId: Int?
    let uid: Int?
    let nickname: FlexibleString?
}

struct CommentStatsDTO: Decodable, Sendable {
    let likeCount: Int?
    let dislikeCount: Int?
    let conversationCount: Int?
}

struct CommentInteractionStateDTO: Decodable, Sendable {
    let liked: FlexibleBool?
    let disliked: FlexibleBool?
}

struct CommentRatingDTO: Decodable, Sendable {
    let ratingStars: Int?
    let legacyRate: Int?
    let readAfterSeconds: Int?
    let readAfterHoursText: String?
}

struct CommentResourceDTO: Decodable, Sendable {
    let type: String?
    let url: String?
    let sourceUrl: String?
    let storedUrl: String?
    let imageUrl: String?
    let width: Int?
    let height: Int?
}

struct CommentDTO: Decodable, Sendable {
    let commentId: Int?
    let rootCommentId: Int?
    let commentType: String?
    let content: FlexibleString?
    let body: FlexibleString?
    let text: FlexibleString?
    let publishTime: FlexibleDate?
    let updateTime: FlexibleDate?
    let createdAt: FlexibleDate?
    let time: FlexibleDate?
    let dateText: FlexibleDate?
    let author: CommentAuthorDTO?
    let user: CommentAuthorDTO?
    let publisher: CommentAuthorDTO?
    let stats: CommentStatsDTO?
    let interactionState: CommentInteractionStateDTO?
    let likeCount: Int?
    let likes: FlexibleInt?
    let liked: FlexibleBool?
    let isLiked: FlexibleBool?
    let replyCount: Int?
    let repliesCount: FlexibleInt?
    let replyPreview: [CommentDTO]?
    let replies: [CommentDTO]?
    let replyList: [CommentDTO]?
    let children: [CommentDTO]?
    let isMine: FlexibleBool?
    let imageUrls: [String]?
    let resources: [CommentResourceDTO]?
    let media: DynamicMediaListDTO?
    let mediaJson: DynamicMediaListDTO?
    let images: DynamicMediaListDTO?
    let imageList: DynamicMediaListDTO?
    let replyTo: FlexibleObject<CommentReplyToDTO>?
    let replyToUser: FlexibleObject<CommentReplyToDTO>?
    let toUser: FlexibleObject<CommentReplyToDTO>?
    let targetUser: FlexibleObject<CommentReplyToDTO>?
    let tid: FlexibleInt?
    let rid: FlexibleInt?
    let replyId: FlexibleInt?
    let id: FlexibleInt?
    let ratingStars: Int?
    let rating: CommentRatingDTO?
    let nickname: FlexibleString?
    let avatarUrl: String?
    let levelName: FlexibleString?
    let medalImageUrls: [String]?
}

struct CommentRatingStateDTO: Decodable, Sendable {
    let hasRated: FlexibleBool?
    let ratingStars: Int?
    let commentId: Int?
}

struct CommentRatingSummaryDTO: Decodable, Sendable {
    let averageRating: Double?
    let ratingCount: Int?
    let ratingDisplayable: FlexibleBool?
    let ratingStatus: String?
    let ratingMinCount: Int?
    let ratingMinWordCount: Int?
}

struct CommentPageDTO: Decodable, Sendable {
    let list: [CommentDTO]?
    let items: [CommentDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?
    let total: Int?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?
    let commentCount: FlexibleInt?
    let rootComment: FlexibleObject<CommentDTO>?
    let ratingState: CommentRatingStateDTO?
    let ratingSummary: CommentRatingSummaryDTO?
    let averageRating: Double?
    let ratingCount: Int?
    let ratingDisplayable: FlexibleBool?
    let ratingStatus: String?
    let ratingMinCount: Int?
    let ratingMinWordCount: Int?
}

struct CommentEmojiDTO: Decodable, Sendable {
    let id: Int?
    let code: String?
    let url: String?
    let width: Int?
    let height: Int?
}

struct CommentEmojiGroupDTO: Decodable, Sendable {
    let id: Int?
    let name: String?
    let type: Int?
    let icon: String?
    let items: [CommentEmojiDTO]?
}

struct CommentEmojiListDTO: Decodable, Sendable {
    let list: [CommentEmojiGroupDTO]?
    let items: [CommentEmojiDTO]?
}

enum CommunityMappers {
    static func url(_ string: String?) -> URL? {
        guard let string else { return nil }
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.replacingOccurrences(of: "&amp;", with: "&")
        if normalized.hasPrefix("//") {
            return URL(string: "https:" + normalized)
        }
        if normalized.hasPrefix("/") {
            return URL(string: "https://www.lightnovel.fun" + normalized)
        }
        return URL(string: normalized)
    }

    static func commentType(_ raw: String?) -> CommentType {
        switch raw?.lowercased() {
        case "topic": .topic
        case "rating": .rating
        case let value?: .unknown(value)
        case nil: .unknown("")
        }
    }

    static func comment(_ dto: CommentDTO) -> Comment {
        let authorDTO = dto.author ?? dto.user ?? dto.publisher
        let author = CommentAuthor(
            uid: authorDTO?.uid ?? 0,
            nickname: authorDTO?.nickname?.value ?? dto.nickname?.value ?? "",
            avatarURL: url(authorDTO?.avatar ?? dto.avatarUrl),
            levelName: authorDTO?.level?.name?.value ?? dto.levelName?.value,
            level: authorDTO?.level?.level,
            medals: medals(authorDTO),
            medalBadges: medalBadges(authorDTO),
            followed: authorDTO?.followed?.value ?? false,
            canDM: authorDTO?.canDm?.value ?? false,
            dmDisabledReason: authorDTO?.dmDisabledReason
        )
        let rawReplies = dto.replies ?? dto.replyList ?? dto.children ?? dto.replyPreview ?? []
        let replyTo = (dto.replyTo ?? dto.replyToUser ?? dto.toUser ?? dto.targetUser)?.value
        let replyToID = replyTo?.commentId.flatMap { $0 > 0 ? $0 : nil }
        let ratingStars = dto.rating?.ratingStars ?? dto.ratingStars
        let identifier = dto.commentId
            ?? dto.tid?.value
            ?? dto.rid?.value
            ?? dto.replyId?.value
            ?? dto.id?.value
            ?? 0
        return Comment(
            id: identifier,
            rootCommentID: dto.rootCommentId ?? 0,
            replyToCommentID: replyToID,
            replyToNickname: replyTo?.nickname?.value,
            author: author,
            content: dto.content?.value ?? dto.body?.value ?? dto.text?.value ?? "",
            media: media(dto),
            publishedAt: dto.publishTime?.date
                ?? dto.createdAt?.date
                ?? dto.time?.date
                ?? dto.dateText?.date,
            likeCount: dto.stats?.likeCount ?? dto.likeCount ?? dto.likes?.value ?? 0,
            liked: dto.interactionState?.liked?.value
                ?? dto.liked?.value
                ?? dto.isLiked?.value
                ?? false,
            replyCount: dto.replyCount ?? dto.repliesCount?.value ?? rawReplies.count,
            replies: rawReplies.map { comment($0) },
            isMine: dto.isMine?.value ?? false,
            ratingStars: ratingStars,
            commentType: commentType(dto.commentType)
        )
    }

    static func commentPage(
        _ dto: CommentPageDTO,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> CommentPage {
        let rawItems = dto.list ?? dto.items ?? []
        let items = rawItems.map { comment($0) }
        let page = dto.pageInfo?.cur ?? dto.pagination?.page ?? requestedPage
        let pageSize = dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let total = dto.pageInfo?.count ?? dto.pagination?.total ?? dto.total

        let hasMore: Bool
        if let value = dto.hasMore?.value {
            hasMore = value
        } else if let value = dto.pageInfo?.hasNext?.value {
            hasMore = value
        } else if let value = dto.hasNext?.value {
            hasMore = value
        } else if let pageCount = dto.pagination?.pageCount {
            hasMore = page < pageCount
        } else if let total, pageSize > 0 {
            hasMore = page * pageSize < total
        } else {
            hasMore = !items.isEmpty && items.count >= pageSize
        }

        let state = dto.ratingState.map {
            RatingState(
                hasRated: $0.hasRated?.value ?? false,
                ratingStars: $0.ratingStars,
                commentID: $0.commentId
            )
        }
        return CommentPage(
            items: items,
            page: page,
            hasMore: hasMore,
            total: total,
            rootComment: dto.rootComment?.value.map { comment($0) },
            ratingState: state,
            ratingSummary: ratingSummary(dto, state: state)
        )
    }

    static func paragraphCommentPage(
        _ dto: CommentPageDTO,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> ParagraphCommentPage {
        let base = commentPage(dto, requestedPage: requestedPage, requestedPageSize: requestedPageSize)
        let count = dto.commentCount?.value ?? base.total
        return ParagraphCommentPage(
            items: base.items,
            page: base.page,
            hasMore: base.hasMore,
            total: count,
            commentCount: count
        )
    }

    static func emojis(_ dto: CommentEmojiListDTO) -> [CommentEmoji] {
        let rawItems = (dto.list ?? []).flatMap { $0.items ?? [] } + (dto.items ?? [])
        var seen = Set<String>()
        var result: [CommentEmoji] = []
        for item in rawItems {
            guard let code = item.code, !code.isEmpty,
                  let rawURL = item.url,
                  rawURL.hasPrefix("http://") || rawURL.hasPrefix("https://"),
                  let url = url(rawURL),
                  seen.insert(code).inserted
            else {
                continue
            }
            result.append(
                CommentEmoji(
                    id: item.id ?? 0,
                    code: code,
                    url: url,
                    width: item.width,
                    height: item.height
                )
            )
        }
        return result
    }

    private static func ratingSummary(_ dto: CommentPageDTO, state: RatingState?) -> RatingSummary? {
        let nested = dto.ratingSummary
        let hasSummary = nested != nil
            || dto.averageRating != nil
            || dto.ratingCount != nil
            || dto.ratingDisplayable != nil
            || dto.ratingStatus != nil
        guard hasSummary else {
            return nil
        }
        let average = nested?.averageRating ?? dto.averageRating
        let count = nested?.ratingCount ?? dto.ratingCount ?? 0
        let explicit = nested?.ratingDisplayable ?? dto.ratingDisplayable
        let status = nested?.ratingStatus ?? dto.ratingStatus
        let minCount = nested?.ratingMinCount ?? dto.ratingMinCount

        var displayable = explicit?.value ?? false
        if status == "insufficient_rating_count" {
            displayable = false
        }
        if count <= 0 {
            displayable = false
        }
        if let average, average <= 0 {
            displayable = false
        }
        if average == nil {
            displayable = false
        }
        if let minCount, count < minCount {
            displayable = false
        }
        return RatingSummary(
            average: displayable ? average : nil,
            count: count,
            displayable: displayable,
            status: status,
            hasRated: state?.hasRated ?? false,
            myStars: state?.ratingStars,
            myCommentID: state?.commentID
        )
    }

    private static func medals(_ dto: CommentAuthorDTO?) -> [String] {
        let raw = (dto?.medals ?? dto?.medalList ?? []).compactMap(\.name)
        return raw.filter { !$0.isEmpty }
    }

    static func medalBadges(_ dto: CommentAuthorDTO?) -> [MedalBadge] {
        var seen = Set<String>()
        var result: [MedalBadge] = []
        for tag in dto?.medals ?? dto?.medalList ?? [] {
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

    private static func media(_ dto: CommentDTO) -> [CommentMedia] {
        var seen = Set<String>()
        var result: [CommentMedia] = []
        let rawMedia = firstNonEmptyMedia(dto.mediaJson)
            ?? firstNonEmptyMedia(dto.media)
            ?? firstNonEmptyMedia(dto.images)
            ?? firstNonEmptyMedia(dto.imageList)
            ?? []
        for item in rawMedia {
            guard let parsed = url(item.resolvedURL), seen.insert(parsed.absoluteString).inserted else {
                continue
            }
            result.append(CommentMedia(url: parsed, width: item.resolvedWidth, height: item.resolvedHeight))
        }
        for raw in dto.imageUrls ?? [] {
            guard let parsed = url(raw), seen.insert(parsed.absoluteString).inserted else {
                continue
            }
            result.append(CommentMedia(url: parsed, width: nil, height: nil))
        }
        for resource in dto.resources ?? [] {
            let raw = resource.url ?? resource.sourceUrl ?? resource.storedUrl ?? resource.imageUrl
            guard let parsed = url(raw), seen.insert(parsed.absoluteString).inserted else {
                continue
            }
            result.append(CommentMedia(url: parsed, width: resource.width, height: resource.height))
        }
        return result
    }

    private static func firstNonEmptyMedia(_ dto: DynamicMediaListDTO?) -> [DynamicMediaDTO]? {
        guard let items = dto?.items, !items.isEmpty else {
            return nil
        }
        return items
    }
}
