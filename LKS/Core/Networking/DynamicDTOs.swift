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
    }

    private enum CodingKeys: String, CodingKey {
        case url, src, imageUrl, image, sourceUrl, storedUrl, resUrl, width, height
    }

    var resolvedURL: String? {
        url ?? src ?? imageUrl ?? image ?? sourceUrl ?? storedUrl ?? resUrl
    }
}

struct DynamicTopicDTO: Decodable, Sendable {
    let id: FlexibleInt?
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
        rawID = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .id))?.value
        rawName = (try? container.decodeIfPresent(FlexibleString.self, forKey: .name))?.value
        rawTagName = (try? container.decodeIfPresent(FlexibleString.self, forKey: .tagName))?.value
        rawLabel = (try? container.decodeIfPresent(FlexibleString.self, forKey: .label))?.value
        rawTitle = (try? container.decodeIfPresent(FlexibleString.self, forKey: .title))?.value
        rawTopic = (try? container.decodeIfPresent(FlexibleString.self, forKey: .topic))?.value
        self.init(rawID: rawID, name: rawName, tagName: rawTagName, label: rawLabel, title: rawTitle, topic: rawTopic)
    }

    private init(rawID: Int?, name: String?, tagName: String?, label: String?, title: String?, topic: String?) {
        self.id = rawID.map { FlexibleInt($0) }
        self.name = name.map { FlexibleString($0) }
        self.tagName = tagName.map { FlexibleString($0) }
        self.label = label.map { FlexibleString($0) }
        self.title = title.map { FlexibleString($0) }
        self.topic = topic.map { FlexibleString($0) }
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, tagName, label, title, topic
    }
}

struct DynamicStatsDTO: Decodable, Sendable {
    let likeCount: FlexibleInt?
    let commentCount: FlexibleInt?
    let favoriteCount: FlexibleInt?
    let favorites: FlexibleInt?
}

struct DynamicInteractionStateDTO: Decodable, Sendable {
    let liked: FlexibleBool?
    let favorited: FlexibleBool?
    let read: FlexibleBool?
}

struct DynamicTargetBriefDTO: Decodable, Sendable {
    let bookId: FlexibleInt?
    let id: FlexibleInt?
    let title: FlexibleString?
    let coverUrl: String?
    let cover: String?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let bookID = try? container.decode(Int.self) {
            bookId = FlexibleInt(bookID)
            id = nil
            title = nil
            coverUrl = nil
            cover = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bookId = try? container.decodeIfPresent(FlexibleInt.self, forKey: .bookId)
        id = try? container.decodeIfPresent(FlexibleInt.self, forKey: .id)
        title = try? container.decodeIfPresent(FlexibleString.self, forKey: .title)
        coverUrl = try? container.decodeIfPresent(String.self, forKey: .coverUrl)
        cover = try? container.decodeIfPresent(String.self, forKey: .cover)
    }

    private enum CodingKeys: String, CodingKey {
        case bookId, id, title, coverUrl, cover
    }
}

struct DynamicItemDTO: Decodable, Sendable {
    let dynamicId: FlexibleInt?
    let id: FlexibleInt?
    let author: CommentAuthorDTO?
    let user: UserProfileObjectDTO?
    let uid: FlexibleInt?
    let nickname: FlexibleString?
    let avatar: String?
    let targetType: FlexibleString?
    let eventType: FlexibleString?
    let title: FlexibleString?
    let summary: FlexibleString?
    let content: FlexibleString?
    let body: FlexibleString?
    let media: [DynamicMediaDTO]?
    let images: [DynamicMediaDTO]?
    let topicTags: [DynamicTopicDTO]?
    let tags: [DynamicTopicDTO]?
    let stats: DynamicStatsDTO?
    let interactionState: DynamicInteractionStateDTO?
    let likeCount: FlexibleInt?
    let commentCount: FlexibleInt?
    let favoriteCount: FlexibleInt?
    let liked: FlexibleBool?
    let favorited: FlexibleBool?
    let read: FlexibleBool?
    let feedTime: FlexibleDate?
    let publishTime: FlexibleDate?
    let createTime: FlexibleDate?
    let createdAt: FlexibleDate?
    let targetBrief: DynamicTargetBriefDTO?
    let book: DynamicTargetBriefDTO?
    let targetBook: DynamicTargetBriefDTO?
}

struct DynamicPageDTO: Decodable, Sendable {
    let list: [DynamicItemDTO]?
    let items: [DynamicItemDTO]?
    let dynamics: [DynamicItemDTO]?
    let feed: [DynamicItemDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?
    let total: FlexibleInt?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?
    let nextCursor: FlexibleString?
    let cursor: FlexibleString?
    let endCursor: FlexibleString?
}

enum DynamicMappers {
    static func dynamicItem(_ dto: DynamicItemDTO) -> DynamicItem? {
        let identifier = dto.dynamicId?.value ?? dto.id?.value ?? 0
        guard identifier > 0 else {
            return nil
        }
        let author = CommentAuthor(
            uid: dto.author?.uid ?? dto.user?.uid?.value ?? dto.uid?.value ?? 0,
            nickname: dto.author?.nickname?.value
                ?? dto.user?.nickname?.value
                ?? dto.nickname?.value
                ?? "",
            avatarURL: CommunityMappers.url(
                dto.author?.avatar ?? dto.user?.avatar ?? dto.user?.avatarUrl ?? dto.avatar
            ),
            levelName: dto.author?.level?.name?.value ?? dto.user?.level?.name,
            level: dto.author?.level?.level ?? dto.user?.level?.level,
            medals: (dto.author?.medals ?? dto.user?.medals ?? []).compactMap(\.name),
            followed: dto.author?.followed?.value ?? dto.user?.followed?.value ?? false,
            canDM: dto.author?.canDm?.value ?? dto.user?.canDm?.value ?? false,
            dmDisabledReason: dto.author?.dmDisabledReason ?? dto.user?.dmDisabledReason
        )
        let summary = dto.summary?.value
        let content = dto.content?.value ?? dto.body?.value ?? summary ?? dto.title?.value ?? ""
        let media = (dto.media ?? dto.images ?? []).compactMap { item -> DynamicMedia? in
            guard let url = CommunityMappers.url(item.resolvedURL) else {
                return nil
            }
            return DynamicMedia(url: url, width: item.width?.value, height: item.height?.value)
        }
        var seenTopics = Set<String>()
        let topics: [TopicTag] = (dto.topicTags ?? dto.tags ?? []).compactMap { raw in
            guard let name = raw.name?.value
                ?? raw.tagName?.value
                ?? raw.label?.value
                ?? raw.title?.value
                ?? raw.topic?.value,
                  !name.isEmpty,
                  seenTopics.insert(name).inserted
            else {
                return nil
            }
            let tagID = raw.id.map { String($0.value ?? 0) }.flatMap { $0 == "0" ? nil : $0 } ?? name
            return TopicTag(id: tagID, name: name)
        }
        let brief = dto.targetBrief ?? dto.book ?? dto.targetBook
        let bookID = brief?.bookId?.value ?? brief?.id?.value ?? 0
        let bookReference: DynamicBookReference? = bookID > 0
            ? DynamicBookReference(
                bookID: bookID,
                title: brief?.title?.value ?? "",
                coverURL: CommunityMappers.url(brief?.coverUrl ?? brief?.cover)
            )
            : nil

        return DynamicItem(
            id: identifier,
            author: author,
            content: content,
            media: media,
            topics: topics,
            bookReference: bookReference,
            eventType: dto.eventType?.value ?? dto.targetType?.value ?? "",
            likeCount: dto.stats?.likeCount?.value ?? dto.likeCount?.value ?? 0,
            commentCount: dto.stats?.commentCount?.value ?? dto.commentCount?.value ?? 0,
            favoriteCount: dto.stats?.favoriteCount?.value
                ?? dto.stats?.favorites?.value
                ?? dto.favoriteCount?.value
                ?? 0,
            liked: dto.interactionState?.liked?.value ?? dto.liked?.value ?? false,
            favorited: dto.interactionState?.favorited?.value ?? dto.favorited?.value ?? false,
            time: dto.feedTime?.date ?? dto.publishTime?.date ?? dto.createTime?.date ?? dto.createdAt?.date,
            read: dto.interactionState?.read?.value ?? dto.read?.value ?? false
        )
    }

    static func dynamicPage(
        _ dto: DynamicPageDTO,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> DynamicPage {
        let raw = dto.list ?? dto.items ?? dto.dynamics ?? dto.feed ?? []
        let items = raw.compactMap(dynamicItem)
        let cur = dto.pageInfo?.cur ?? dto.pagination?.page
        let uiPage = max(cur ?? requestedPage, 1)
        let pageSize = dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let total = dto.pageInfo?.count ?? dto.pagination?.total ?? dto.total?.value
        let hasMore = UserMappers.hasMore(
            hasNext: dto.pageInfo?.hasNext ?? dto.hasNext,
            hasMore: dto.hasMore,
            uiPage: uiPage,
            pageCount: dto.pagination?.pageCount,
            total: total,
            pageSize: pageSize,
            itemCount: items.count
        )
        let nextCursor = dto.nextCursor?.value ?? dto.cursor?.value ?? dto.endCursor?.value
        return DynamicPage(
            items: items,
            page: uiPage,
            hasMore: hasMore,
            total: total,
            nextCursor: nextCursor
        )
    }
}
