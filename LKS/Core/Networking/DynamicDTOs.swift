import Foundation

struct DynamicMediaDTO: Decodable, Sendable {
    let url: String?
    let src: String?
    let imageUrl: String?
    let image: String?
    let sourceUrl: String?
    let storedUrl: String?
    let resUrl: String?
    let width: FlexibleInt?
    let height: FlexibleInt?
    let w: FlexibleInt?
    let h: FlexibleInt?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let raw = try? container.decode(String.self) {
            url = raw
            src = nil
            imageUrl = nil
            image = nil
            sourceUrl = nil
            storedUrl = nil
            resUrl = nil
            width = nil
            height = nil
            w = nil
            h = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try? container.decodeIfPresent(String.self, forKey: .url)
        src = try? container.decodeIfPresent(String.self, forKey: .src)
        imageUrl = try? container.decodeIfPresent(String.self, forKey: .imageUrl)
        image = try? container.decodeIfPresent(String.self, forKey: .image)
        sourceUrl = try? container.decodeIfPresent(String.self, forKey: .sourceUrl)
        storedUrl = try? container.decodeIfPresent(String.self, forKey: .storedUrl)
        resUrl = try? container.decodeIfPresent(String.self, forKey: .resUrl)
        width = try? container.decodeIfPresent(FlexibleInt.self, forKey: .width)
        height = try? container.decodeIfPresent(FlexibleInt.self, forKey: .height)
        w = try? container.decodeIfPresent(FlexibleInt.self, forKey: .w)
        h = try? container.decodeIfPresent(FlexibleInt.self, forKey: .h)
    }

    private enum CodingKeys: String, CodingKey {
        case url, src, imageUrl, image, sourceUrl, storedUrl, resUrl, width, height, w, h
    }

    var resolvedURL: String? {
        url ?? resUrl ?? storedUrl ?? sourceUrl ?? src ?? image ?? imageUrl
    }

    var resolvedWidth: Int? {
        width?.value ?? w?.value
    }

    var resolvedHeight: Int? {
        height?.value ?? h?.value
    }
}

struct DynamicMediaListDTO: Decodable, Sendable {
    let items: [DynamicMediaDTO]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let list = try? container.decode([DynamicMediaDTO].self) {
            items = list
            return
        }
        if let string = try? container.decode(String.self) {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if let data = trimmed.data(using: .utf8),
               let decoded = try? JSONDecoder().decode([DynamicMediaDTO].self, from: data) {
                items = decoded
                return
            }
            if let data = trimmed.data(using: .utf8),
               let decoded = try? JSONDecoder().decode(DynamicMediaDTO.self, from: data) {
                items = [decoded]
                return
            }
            items = []
            return
        }
        if let single = try? container.decode(DynamicMediaDTO.self) {
            items = [single]
            return
        }
        items = []
    }
}

struct DynamicTopicDTO: Decodable, Sendable {
    let id: FlexibleInt?
    let topicTagId: FlexibleInt?
    let tagId: FlexibleString?
    let name: FlexibleString?
    let tagName: FlexibleString?
    let label: FlexibleString?
    let title: FlexibleString?
    let topic: FlexibleString?

    init(from decoder: Decoder) throws {
        var rawID: Int?
        var rawName: String?
        var rawTagName: String?
        var rawLabel: String?
        var rawTitle: String?
        var rawTopic: String?

        if let container = try? decoder.singleValueContainer() {
            if let string = try? container.decode(String.self) {
                rawID = nil
                rawName = string
                rawTagName = nil
                rawLabel = nil
                rawTitle = nil
                rawTopic = nil
                self.init(rawID: rawID, name: rawName, tagName: rawTagName, label: rawLabel, title: rawTitle, topic: rawTopic)
                return
            }
            if let int = try? container.decode(Int.self) {
                rawID = int
                rawName = nil
                rawTagName = nil
                rawLabel = nil
                rawTitle = nil
                rawTopic = nil
                self.init(rawID: rawID, name: rawName, tagName: rawTagName, label: rawLabel, title: rawTitle, topic: rawTopic)
                return
            }
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        rawID = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .topicTagId))?.value
            ?? (try? container.decodeIfPresent(FlexibleInt.self, forKey: .id))?.value
        rawName = (try? container.decodeIfPresent(FlexibleString.self, forKey: .name))?.value
        rawTagName = (try? container.decodeIfPresent(FlexibleString.self, forKey: .tagName))?.value
        rawLabel = (try? container.decodeIfPresent(FlexibleString.self, forKey: .label))?.value
        rawTitle = (try? container.decodeIfPresent(FlexibleString.self, forKey: .title))?.value
        rawTopic = (try? container.decodeIfPresent(FlexibleString.self, forKey: .topic))?.value
        let rawTagID = (try? container.decodeIfPresent(FlexibleString.self, forKey: .tagId))?.value
        self.init(rawID: rawID, name: rawName, tagName: rawTagName, label: rawLabel, title: rawTitle, topic: rawTopic, rawTagID: rawTagID)
    }

    private init(
        rawID: Int?,
        name: String?,
        tagName: String?,
        label: String?,
        title: String?,
        topic: String?,
        rawTagID: String? = nil
    ) {
        id = rawID.map { FlexibleInt($0) }
        topicTagId = nil
        tagId = rawTagID.map { FlexibleString($0) }
        self.name = name.map { FlexibleString($0) }
        self.tagName = tagName.map { FlexibleString($0) }
        self.label = label.map { FlexibleString($0) }
        self.title = title.map { FlexibleString($0) }
        self.topic = topic.map { FlexibleString($0) }
    }

    private enum CodingKeys: String, CodingKey {
        case id, topicTagId, tagId, name, tagName, label, title, topic
    }

    var resolvedID: String? {
        if let tagID = tagId?.value, !tagID.isEmpty {
            return tagID
        }
        guard let value = id?.value ?? topicTagId?.value, value != 0 else {
            return nil
        }
        return String(value)
    }

    var resolvedName: String? {
        name?.value ?? tagName?.value ?? label?.value ?? title?.value ?? topic?.value
    }
}

struct DynamicTopicListDTO: Decodable, Sendable {
    let items: [DynamicTopicDTO]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let list = try? container.decode([DynamicTopicDTO].self) {
            items = list
            return
        }
        if let string = try? container.decode(String.self),
           let data = string.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([DynamicTopicDTO].self, from: data) {
            items = decoded
            return
        }
        items = []
    }
}

struct DynamicStatsDTO: Decodable, Sendable {
    let likeCount: FlexibleInt?
    let commentCount: FlexibleInt?
    let favoriteCount: FlexibleInt?
    let favorites: FlexibleInt?
    let likes: FlexibleInt?
    let comments: FlexibleInt?
}

struct DynamicInteractionStateDTO: Decodable, Sendable {
    let liked: FlexibleBool?
    let favorited: FlexibleBool?
    let read: FlexibleBool?
}

struct DynamicTargetBriefDTO: Decodable, Sendable {
    let bookId: FlexibleInt?
    let rawBookId: FlexibleInt?
    let articleId: FlexibleInt?
    let aid: FlexibleInt?
    let targetId: FlexibleInt?
    let id: FlexibleInt?
    let title: FlexibleString?
    let bookTitle: FlexibleString?
    let bookName: FlexibleString?
    let name: FlexibleString?
    let coverUrl: String?
    let cover: String?
    let bookCover: String?
    let imageUrl: String?
    let image: String?
    let targetType: FlexibleString?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let bookID = try? container.decode(Int.self) {
            bookId = FlexibleInt(bookID)
            rawBookId = nil
            articleId = nil
            aid = nil
            targetId = nil
            id = nil
            title = nil
            bookTitle = nil
            bookName = nil
            name = nil
            coverUrl = nil
            cover = nil
            bookCover = nil
            imageUrl = nil
            image = nil
            targetType = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bookId = try? container.decodeIfPresent(FlexibleInt.self, forKey: .bookId)
        rawBookId = try? container.decodeIfPresent(FlexibleInt.self, forKey: .rawBookId)
        articleId = try? container.decodeIfPresent(FlexibleInt.self, forKey: .articleId)
        aid = try? container.decodeIfPresent(FlexibleInt.self, forKey: .aid)
        targetId = try? container.decodeIfPresent(FlexibleInt.self, forKey: .targetId)
        id = try? container.decodeIfPresent(FlexibleInt.self, forKey: .id)
        title = try? container.decodeIfPresent(FlexibleString.self, forKey: .title)
        bookTitle = try? container.decodeIfPresent(FlexibleString.self, forKey: .bookTitle)
        bookName = try? container.decodeIfPresent(FlexibleString.self, forKey: .bookName)
        name = try? container.decodeIfPresent(FlexibleString.self, forKey: .name)
        coverUrl = try? container.decodeIfPresent(String.self, forKey: .coverUrl)
        cover = try? container.decodeIfPresent(String.self, forKey: .cover)
        bookCover = try? container.decodeIfPresent(String.self, forKey: .bookCover)
        imageUrl = try? container.decodeIfPresent(String.self, forKey: .imageUrl)
        image = try? container.decodeIfPresent(String.self, forKey: .image)
        targetType = try? container.decodeIfPresent(FlexibleString.self, forKey: .targetType)
    }

    private enum CodingKeys: String, CodingKey {
        case bookId, rawBookId, articleId, aid, targetId, id
        case title, bookTitle, bookName, name
        case coverUrl, cover, bookCover, imageUrl, image
        case targetType
    }

    var resolvedBookID: Int? {
        let explicit = [bookId?.value, rawBookId?.value, articleId?.value, aid?.value]
            .compactMap { $0 }
            .first(where: { $0 > 0 })
        if let explicit {
            return explicit
        }
        let type = targetType?.value.lowercased() ?? ""
        guard type == "book" || type == "article" || type == "book_created" else {
            return nil
        }
        return [targetId?.value, id?.value].compactMap { $0 }.first(where: { $0 > 0 })
    }

    var resolvedTitle: String? {
        [title, bookTitle, bookName, name]
            .compactMap { $0?.value }
            .first(where: { !$0.isEmpty })
    }

    var resolvedCoverURL: String? {
        [coverUrl, cover, bookCover, imageUrl, image]
            .compactMap { $0 }
            .first(where: { !$0.isEmpty })
    }
}

struct DynamicTargetDetailDTO: Decodable, Sendable {
    let book: DynamicTargetBriefDTO?
    let quoteBook: DynamicTargetBriefDTO?
    let bookDetail: DynamicTargetBriefDTO?
    let bookInfo: DynamicTargetBriefDTO?
    let bookBrief: DynamicTargetBriefDTO?
    let sourceBook: DynamicTargetBriefDTO?
    let target: DynamicTargetBriefDTO?
    let article: DynamicTargetBriefDTO?

    var candidates: [DynamicTargetBriefDTO] {
        [book, quoteBook, bookDetail, bookInfo, bookBrief, sourceBook, target, article].compactMap { $0 }
    }
}

struct DynamicItemDTO: Decodable, Sendable {
    let dynamicId: FlexibleInt?
    let id: FlexibleInt?
    let feedId: FlexibleInt?
    let author: CommentAuthorDTO?
    let user: UserProfileObjectDTO?
    let publisher: CommentAuthorDTO?
    let uid: FlexibleInt?
    let nickname: FlexibleString?
    let avatar: String?
    let targetType: FlexibleString?
    let eventType: FlexibleString?
    let type: FlexibleString?
    let title: FlexibleString?
    let subject: FlexibleString?
    let summary: FlexibleString?
    let contentPreview: FlexibleString?
    let excerpt: FlexibleString?
    let content: FlexibleString?
    let contentText: FlexibleString?
    let body: FlexibleString?
    let text: FlexibleString?
    let media: DynamicMediaListDTO?
    let mediaJson: DynamicMediaListDTO?
    let images: DynamicMediaListDTO?
    let imageList: DynamicMediaListDTO?
    let topicTags: DynamicTopicListDTO?
    let tags: DynamicTopicListDTO?
    let stats: DynamicStatsDTO?
    let interactionState: DynamicInteractionStateDTO?
    let likeCount: FlexibleInt?
    let likes: FlexibleInt?
    let commentCount: FlexibleInt?
    let comments: FlexibleInt?
    let favoriteCount: FlexibleInt?
    let liked: FlexibleBool?
    let favorited: FlexibleBool?
    let read: FlexibleBool?
    let unread: FlexibleBool?
    let isUnread: FlexibleBool?
    let feedTime: FlexibleDate?
    let distributionFeedTime: FlexibleDate?
    let publishTime: FlexibleDate?
    let createTime: FlexibleDate?
    let createdAt: FlexibleDate?
    let time: FlexibleDate?
    let targetBrief: DynamicTargetBriefDTO?
    let targetDetail: DynamicTargetDetailDTO?
    let book: DynamicTargetBriefDTO?
    let targetBook: DynamicTargetBriefDTO?
    let quoteBook: DynamicTargetBriefDTO?
}

struct DynamicDetailEnvelopeDTO: Decodable, Sendable {
    let dynamic: DynamicItemDTO?
    let detail: DynamicItemDTO?
    let item: DynamicItemDTO?
}

struct DynamicPageDTO: Decodable, Sendable {
    let list: [DynamicItemDTO]?
    let items: [DynamicItemDTO]?
    let dynamics: [DynamicItemDTO]?
    let feed: [DynamicItemDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?
    let page: FlexibleInt?
    let pageSize: FlexibleInt?
    let total: FlexibleInt?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?
    let nextCursor: FlexibleString?
    let cursor: FlexibleString?
    let endCursor: FlexibleString?
}

struct DynamicUnreadDTO: Decodable, Sendable {
    let allUnread: FlexibleInt?
    let followUnread: FlexibleInt?
    let newsUnread: FlexibleInt?
    let storageReady: FlexibleBool?
}

enum DynamicMappers {
    static func dynamicItem(_ dto: DynamicItemDTO) -> DynamicItem? {
        let identifier = dto.dynamicId?.value ?? dto.id?.value ?? dto.feedId?.value ?? 0
        guard identifier > 0 else {
            return nil
        }
        let authorDTO = dto.author ?? dto.publisher
        let author = CommentAuthor(
            uid: authorDTO?.uid ?? dto.user?.uid?.value ?? dto.uid?.value ?? 0,
            nickname: firstNonEmpty([
                authorDTO?.nickname?.value,
                dto.user?.nickname?.value,
                dto.nickname?.value
            ]) ?? "",
            avatarURL: CommunityMappers.url(firstNonEmpty([
                authorDTO?.avatar,
                dto.user?.avatar,
                dto.user?.avatarUrl,
                dto.avatar
            ])),
            levelName: authorDTO?.level?.name?.value ?? dto.user?.level?.name,
            level: authorDTO?.level?.level ?? dto.user?.level?.level,
            medals: (authorDTO?.medals ?? dto.user?.medals ?? []).compactMap(\.name),
            followed: authorDTO?.followed?.value ?? dto.user?.followed?.value ?? false,
            canDM: authorDTO?.canDm?.value ?? dto.user?.canDm?.value ?? false,
            dmDisabledReason: authorDTO?.dmDisabledReason ?? dto.user?.dmDisabledReason
        )
        let title = firstNonEmpty([dto.title?.value, dto.subject?.value]) ?? ""
        let summary = firstNonEmpty([
            dto.summary?.value,
            dto.contentPreview?.value,
            dto.excerpt?.value
        ]) ?? ""
        let content = firstNonEmpty([
            dto.content?.value,
            dto.contentText?.value,
            dto.body?.value,
            dto.text?.value,
            summary,
            title
        ]) ?? ""
        let rawMedia = firstNonEmptyMedia(dto.media)
            ?? firstNonEmptyMedia(dto.mediaJson)
            ?? firstNonEmptyMedia(dto.images)
            ?? firstNonEmptyMedia(dto.imageList)
            ?? []
        let media = rawMedia.compactMap { item -> DynamicMedia? in
            guard let url = CommunityMappers.url(item.resolvedURL) else {
                return nil
            }
            return DynamicMedia(url: url, width: item.resolvedWidth, height: item.resolvedHeight)
        }
        let rawTopics = firstNonEmptyTopics(dto.topicTags)
            ?? firstNonEmptyTopics(dto.tags)
            ?? []
        var seenTopics = Set<String>()
        let topics: [TopicTag] = rawTopics.compactMap { raw in
            guard let name = raw.resolvedName,
                  !name.isEmpty,
                  seenTopics.insert(name).inserted
            else {
                return nil
            }
            return TopicTag(id: raw.resolvedID ?? name, name: name)
        }
        let briefCandidates = [dto.targetBrief, dto.book, dto.targetBook, dto.quoteBook]
            .compactMap { $0 } + (dto.targetDetail?.candidates ?? [])
        let bookReference = briefCandidates.compactMap { brief -> DynamicBookReference? in
            guard let bookID = brief.resolvedBookID else {
                return nil
            }
            return DynamicBookReference(
                bookID: bookID,
                title: brief.resolvedTitle ?? "",
                coverURL: CommunityMappers.url(brief.resolvedCoverURL)
            )
        }.first

        let read: Bool
        if let value = dto.interactionState?.read?.value {
            read = value
        } else if let unread = dto.unread?.value ?? dto.isUnread?.value {
            read = !unread
        } else if let value = dto.read?.value {
            read = value
        } else {
            read = false
        }

        let feedDTO = dto.feedTime ?? dto.distributionFeedTime
        let time = feedDTO?.date
            ?? dto.createdAt?.date
            ?? dto.publishTime?.date
            ?? dto.createTime?.date
            ?? dto.time?.date
        let feedTimeText: String?
        if let raw = feedDTO?.rawText?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            feedTimeText = raw
        } else if let date = feedDTO?.date {
            feedTimeText = feedTimeString(from: date)
        } else {
            feedTimeText = nil
        }

        return DynamicItem(
            id: identifier,
            author: author,
            content: content,
            media: media,
            topics: topics,
            bookReference: bookReference,
            eventType: firstNonEmpty([
                dto.eventType?.value,
                dto.type?.value,
                dto.targetType?.value
            ]) ?? "",
            likeCount: dto.stats?.likeCount?.value
                ?? dto.stats?.likes?.value
                ?? dto.likeCount?.value
                ?? dto.likes?.value
                ?? 0,
            commentCount: dto.stats?.commentCount?.value
                ?? dto.stats?.comments?.value
                ?? dto.commentCount?.value
                ?? dto.comments?.value
                ?? 0,
            favoriteCount: dto.stats?.favoriteCount?.value
                ?? dto.stats?.favorites?.value
                ?? dto.favoriteCount?.value
                ?? 0,
            liked: dto.interactionState?.liked?.value ?? dto.liked?.value ?? false,
            favorited: dto.interactionState?.favorited?.value ?? dto.favorited?.value ?? false,
            time: time,
            read: read,
            title: title,
            summary: summary,
            feedTimeText: feedTimeText
        )
    }

    static func dynamicDetail(_ envelope: DynamicDetailEnvelopeDTO) -> DynamicItem? {
        guard let dto = envelope.dynamic ?? envelope.detail ?? envelope.item else {
            return nil
        }
        return dynamicItem(dto)
    }

    static func dynamicPage(
        _ dto: DynamicPageDTO,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> DynamicPage {
        let raw = dto.list ?? dto.items ?? dto.dynamics ?? dto.feed ?? []
        let items = raw.compactMap(dynamicItem)
        let cur = dto.pageInfo?.cur ?? dto.page?.value ?? dto.pagination?.page
        let uiPage = max(cur ?? requestedPage, 1)
        let pageSize = dto.pageInfo?.size ?? dto.pageSize?.value ?? dto.pagination?.pageSize ?? requestedPageSize
        let total = dto.pageInfo?.count ?? dto.pagination?.total ?? dto.total?.value
        let hasMore = UserMappers.hasMore(
            hasNext: dto.hasNext ?? dto.pageInfo?.hasNext,
            hasMore: dto.hasMore,
            uiPage: uiPage,
            pageCount: dto.pagination?.pageCount,
            total: total,
            pageSize: pageSize,
            itemCount: items.count
        )
        let nextCursor = firstNonEmpty([
            dto.nextCursor?.value,
            dto.cursor?.value,
            dto.endCursor?.value,
            dto.pageInfo?.nextCursor?.value
        ])
        return DynamicPage(
            items: items,
            page: uiPage,
            hasMore: hasMore,
            total: total,
            nextCursor: nextCursor
        )
    }

    static func dynamicUnread(_ dto: DynamicUnreadDTO) -> DynamicUnread {
        DynamicUnread(
            allUnread: max(dto.allUnread?.value ?? 0, 0),
            followUnread: max(dto.followUnread?.value ?? 0, 0),
            newsUnread: max(dto.newsUnread?.value ?? 0, 0),
            storageReady: dto.storageReady?.value ?? false
        )
    }

    private static func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }

    private static func firstNonEmptyMedia(_ dto: DynamicMediaListDTO?) -> [DynamicMediaDTO]? {
        guard let items = dto?.items, !items.isEmpty else {
            return nil
        }
        return items
    }

    private static func firstNonEmptyTopics(_ dto: DynamicTopicListDTO?) -> [DynamicTopicDTO]? {
        guard let items = dto?.items, !items.isEmpty else {
            return nil
        }
        return items
    }

    private static func feedTimeString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: date)
    }
}
