import Foundation

struct MessageTextDTO: Decodable, Sendable {
    let value: String

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer() {
            if container.decodeNil() {
                value = ""
                return
            }
            if let string = try? container.decode(String.self) {
                value = string
                return
            }
            if let int = try? container.decode(Int.self) {
                value = String(int)
                return
            }
            if let double = try? container.decode(Double.self) {
                value = double == double.rounded() ? String(Int(double)) : String(double)
                return
            }
        }
        if let container = try? decoder.container(keyedBy: CodingKeys.self) {
            let candidates: [CodingKeys] = [.contentText, .content, .text, .summary, .body, .message, .title]
            for key in candidates {
                if let nested = try? container.decodeIfPresent(MessageTextDTO.self, forKey: key),
                   !nested.value.isEmpty {
                    value = nested.value
                    return
                }
            }
        }
        value = ""
    }

    private enum CodingKeys: String, CodingKey {
        case contentText, content, text, summary, body, message, title
    }
}

struct MessageUserDTO: Decodable, Sendable {
    let uid: Int?
    let nickname: String?
    let avatar: String?
    let levelName: String?
    let level: Int?
    let medals: [String]
    let followed: Bool?
    let canDm: Bool?
    let dmDisabledReason: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        uid = Self.firstInt(container, [.uid, .userId, .id])
        let nicknameValue = Self.firstText(container, [.nickname, .username, .name, .nickName]) ?? ""
        nickname = nicknameValue.trimmingCharacters(in: .whitespacesAndNewlines)
        avatar = Self.firstText(container, [.avatar, .avatarUrl, .headimg, .headImg, .headimgurl, .face])

        let levelDTO = (try? container.decodeIfPresent(LevelInfoDTO.self, forKey: .level)) ?? nil
        levelName = levelDTO?.name ?? Self.firstText(container, [.levelName])
        level = levelDTO?.level ?? Self.firstInt(container, [.level])

        let medalDTOs = (try? container.decodeIfPresent([FlexibleTagDTO].self, forKey: .medals))
            ?? (try? container.decodeIfPresent([FlexibleTagDTO].self, forKey: .medalList))
            ?? nil
        medals = (medalDTOs ?? []).compactMap { tag in
            guard let name = tag.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
                return nil
            }
            return name
        }
        followed = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .followed))?.value
        canDm = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .canDm))?.value
        dmDisabledReason = Self.firstText(container, [.dmDisabledReason])
    }

    private enum CodingKeys: String, CodingKey {
        case uid, userId, id, nickname, username, name, nickName, avatar, avatarUrl
        case headimg, headImg, headimgurl, face, level, levelName, medals, medalList
        case followed, canDm, dmDisabledReason
    }

    private static func firstInt(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> Int? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleInt.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func firstText(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> String? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(MessageTextDTO.self, forKey: key))?.value,
               !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        return nil
    }
}

struct MessageSummaryDTO: Decodable, Sendable {
    let unreadCount: Int?
    let replyCount: Int?
    let mentionCount: Int?
    let likeCount: Int?
    let fanCount: Int?
    let systemCount: Int?
    let dmCount: Int?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        unreadCount = Self.firstInt(container, [.unreadCount, .totalUnread])
        replyCount = Self.firstInt(container, [.replyCount, .replies])
        mentionCount = Self.firstInt(container, [.mentionCount, .mentions])
        likeCount = Self.firstInt(container, [.likeCount, .likes])
        fanCount = Self.firstInt(container, [.fanCount, .fans])
        systemCount = Self.firstInt(container, [.systemCount, .notifications])
        dmCount = Self.firstInt(container, [.dmCount, .dmUnread])
    }

    private enum CodingKeys: String, CodingKey {
        case unreadCount, totalUnread, replyCount, replies, mentionCount, mentions
        case likeCount, likes, fanCount, fans, systemCount, notifications, dmCount, dmUnread
    }

    private static func firstInt(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> Int? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleInt.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }
}

struct MessageItemDTO: Decodable, Sendable {
    let messageId: Int?
    let id: Int?
    let user: MessageUserDTO?
    let sender: MessageUserDTO?
    let sourceUser: MessageUserDTO?
    let messageKind: String?
    let categoryCode: String?
    let categoryText: String?
    let sourceName: String?
    let sourceAvatar: String?
    let title: String?
    let content: String?
    let contentText: String?
    let message: String?
    let quoteText: String?
    let relatedTitle: String?
    let targetType: String?
    let targetUrl: String?
    let contentTargetUrl: String?
    let quoteTargetUrl: String?
    let relatedTargetUrl: String?
    let jumpType: String?
    let jumpTarget: String?
    let jumpValue: String?
    let targetBookId: Int?
    let targetVolumeId: Int?
    let targetChapterId: Int?
    let targetDynamicId: Int?
    let targetCommentId: Int?
    let targetReplyId: Int?
    let rootCommentId: Int?
    let targetUserId: Int?
    let userId: Int?
    let targetId: Int?
    let paragraphNo: Int?
    let paragraphHash: String?
    let bodyVersion: Int?
    let createdAt: Date?
    let time: Date?
    let unread: Bool?
    let likeUsers: [MessageUserDTO]?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        messageId = Self.firstInt(container, [.messageId])
        id = Self.firstInt(container, [.id])
        user = Self.firstUser(container, [.user])
        sender = Self.firstUser(container, [.sender])
        sourceUser = Self.firstUser(container, [.sourceUser])
        messageKind = Self.firstText(container, [.messageKind])
        categoryCode = Self.firstText(container, [.categoryCode])
        categoryText = Self.firstText(container, [.categoryText])
        sourceName = Self.firstText(container, [.sourceName])
        sourceAvatar = Self.firstText(container, [.sourceAvatar])
        title = Self.firstText(container, [.title])
        content = Self.firstText(container, [.content])
        contentText = Self.firstText(container, [.contentText])
        message = Self.firstText(container, [.message])
        quoteText = Self.firstText(container, [.quoteText])
        relatedTitle = Self.firstText(container, [.relatedTitle])
        targetType = Self.firstText(container, [.targetType])
        targetUrl = Self.firstText(container, [.targetUrl])
        contentTargetUrl = Self.firstText(container, [.contentTargetUrl])
        quoteTargetUrl = Self.firstText(container, [.quoteTargetUrl])
        relatedTargetUrl = Self.firstText(container, [.relatedTargetUrl])
        jumpType = Self.firstText(container, [.jumpType])
        jumpTarget = Self.firstText(container, [.jumpTarget])
        jumpValue = Self.firstText(container, [.jumpValue])
        targetBookId = Self.firstInt(container, [.targetBookId])
        targetVolumeId = Self.firstInt(container, [.targetVolumeId])
        targetChapterId = Self.firstInt(container, [.targetChapterId])
        targetDynamicId = Self.firstInt(container, [.targetDynamicId])
        targetCommentId = Self.firstInt(container, [.targetCommentId])
        targetReplyId = Self.firstInt(container, [.targetReplyId])
        rootCommentId = Self.firstInt(container, [.rootCommentId])
        targetUserId = Self.firstInt(container, [.targetUserId])
        userId = Self.firstInt(container, [.userId])
        targetId = Self.firstInt(container, [.targetId])
        paragraphNo = Self.firstInt(container, [.paragraphNo])
        paragraphHash = Self.firstText(container, [.paragraphHash])
        bodyVersion = Self.firstInt(container, [.bodyVersion])
        let created = (try? container.decodeIfPresent(FlexibleDate.self, forKey: .createdAt))?.date
        let timeValue = (try? container.decodeIfPresent(FlexibleDate.self, forKey: .time))?.date
        createdAt = created ?? timeValue
        time = timeValue
        unread = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .unread))?.value
        likeUsers = (try? container.decodeIfPresent([MessageUserDTO].self, forKey: .likeUsers))
            ?? (try? container.decodeIfPresent([MessageUserDTO].self, forKey: .likeUserList))
            ?? nil
    }

    private enum CodingKeys: String, CodingKey {
        case messageId, id, user, sender, sourceUser, messageKind, categoryCode, categoryText
        case sourceName, sourceAvatar, title, content, contentText, message, quoteText
        case relatedTitle, targetType, targetUrl, contentTargetUrl, quoteTargetUrl
        case relatedTargetUrl, jumpType, jumpTarget, jumpValue, targetBookId, targetVolumeId
        case targetChapterId, targetDynamicId, targetCommentId, targetReplyId, rootCommentId
        case targetUserId, userId, targetId, paragraphNo, paragraphHash, bodyVersion
        case createdAt, time, unread, likeUsers, likeUserList
    }

    private static func firstInt(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> Int? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleInt.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func firstText(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> String? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(MessageTextDTO.self, forKey: key))?.value {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    return trimmed
                }
            }
        }
        return nil
    }

    private static func firstUser(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> MessageUserDTO? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(MessageUserDTO.self, forKey: key)) ?? nil {
                return value
            }
            if let value = (try? container.decodeIfPresent(FlexibleObject<MessageUserDTO>.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }
}

struct MessagePageInfoDTO: Decodable, Sendable {
    let count: Int?
    let size: Int?
    let cur: Int?
    let hasNext: Bool?
    let pageCount: Int?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        count = Self.firstInt(container, [.count, .total])
        size = Self.firstInt(container, [.size, .pageSize, .perPage])
        cur = Self.firstInt(container, [.cur, .page, .currentPage])
        hasNext = Self.firstBool(container, [.hasNext, .hasMore])
        pageCount = Self.firstInt(container, [.pageCount, .totalPage, .pageTotal])
    }

    private enum CodingKeys: String, CodingKey {
        case count, total, size, pageSize, perPage, cur, page, currentPage
        case hasNext, hasMore, pageCount, totalPage, pageTotal
    }

    private static func firstInt(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> Int? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleInt.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func firstBool(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ keys: [CodingKeys]
    ) -> Bool? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleBool.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }
}

struct MessagePageDTO: Decodable, Sendable {
    let list: [MessageItemDTO]?
    let items: [MessageItemDTO]?
    let cards: [MessageItemDTO]?
    let pageInfo: MessagePageInfoDTO?
    let pagination: MessagePageInfoDTO?
    let page: FlexibleInt?
    let pageSize: FlexibleInt?
    let total: FlexibleInt?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?
    let pageCount: FlexibleInt?
}

enum MessageMappers {
    static func summary(_ dto: MessageSummaryDTO) -> MessageSummary {
        MessageSummary(
            unreadCount: dto.unreadCount ?? 0,
            replyCount: dto.replyCount ?? 0,
            mentionCount: dto.mentionCount ?? 0,
            likeCount: dto.likeCount ?? 0,
            fanCount: dto.fanCount ?? 0,
            systemCount: dto.systemCount ?? 0,
            dmCount: dto.dmCount ?? 0
        )
    }

    static func user(_ dto: MessageUserDTO) -> CommentAuthor {
        CommentAuthor(
            uid: dto.uid ?? 0,
            nickname: dto.nickname ?? "",
            avatarURL: CommunityMappers.url(dto.avatar),
            levelName: dto.levelName,
            level: dto.level,
            medals: dto.medals,
            followed: dto.followed ?? false,
            canDM: dto.canDm ?? false,
            dmDisabledReason: dto.dmDisabledReason
        )
    }

    static func item(
        _ dto: MessageItemDTO,
        category: MessageCategory,
        fallbackID: Int? = nil
    ) -> MessageItem? {
        let identifier = dto.messageId ?? dto.id ?? fallbackID ?? 0
        guard identifier > 0 else {
            return nil
        }
        let authorDTO = dto.user ?? dto.sender ?? dto.sourceUser
        let author = authorDTO.map { user($0) }
        let sourceName = clean(dto.sourceName) ?? author?.nickname
        let title = clean(dto.title)
            ?? clean(dto.categoryText)
            ?? category.displayName
        let content = clean(dto.content)
            ?? clean(dto.contentText)
            ?? clean(dto.message)
            ?? title
        let targetUserID = dto.targetUserId ?? dto.userId ?? (dto.targetType?.lowercased().contains("user") == true ? dto.targetId : nil)
        let fields = MessageTargetFields(
            targetType: dto.targetType,
            targetURL: dto.targetUrl,
            contentTargetURL: dto.contentTargetUrl,
            quoteTargetURL: dto.quoteTargetUrl,
            relatedTargetURL: dto.relatedTargetUrl,
            targetBookID: dto.targetBookId,
            targetVolumeID: dto.targetVolumeId,
            targetChapterID: dto.targetChapterId,
            targetDynamicID: dto.targetDynamicId,
            targetCommentID: dto.targetCommentId,
            targetReplyID: dto.targetReplyId,
            rootCommentID: dto.rootCommentId,
            targetUserID: targetUserID,
            targetID: dto.targetId,
            jumpType: dto.jumpType,
            jumpTarget: dto.jumpTarget,
            jumpValue: dto.jumpValue,
            paragraphNo: dto.paragraphNo,
            paragraphHash: dto.paragraphHash,
            bodyVersion: dto.bodyVersion,
            sourceUserUID: author?.uid,
            category: category
        )
        let resolution = MessageTargetParser.resolve(fields)
        let avatar = CommunityMappers.url(dto.sourceAvatar) ?? author?.avatarURL
        return MessageItem(
            id: identifier,
            category: category,
            title: title,
            content: content,
            quoteText: clean(dto.quoteText),
            sourceUser: author,
            sourceName: sourceName,
            avatarURL: avatar,
            time: dto.createdAt ?? dto.time,
            unread: dto.unread ?? false,
            target: resolution.target,
            likeUsers: (dto.likeUsers ?? []).map { user($0) },
            relatedTitle: clean(dto.relatedTitle),
            targetType: dto.targetType,
            targetURL: CommunityMappers.url(dto.targetUrl),
            contentTargetURL: CommunityMappers.url(dto.contentTargetUrl),
            quoteTargetURL: CommunityMappers.url(dto.quoteTargetUrl),
            relatedTargetURL: CommunityMappers.url(dto.relatedTargetUrl),
            rawBookID: resolution.bookID,
            rawVolumeID: resolution.volumeID,
            rawChapterID: resolution.chapterID,
            rawDynamicID: resolution.dynamicID,
            rawCommentID: resolution.commentID,
            rawReplyID: resolution.replyID,
            rawRootCommentID: resolution.rootCommentID,
            rawParagraphNo: resolution.paragraphNo,
            rawParagraphHash: resolution.paragraphHash,
            rawBodyVersion: resolution.bodyVersion,
            messageKind: clean(dto.messageKind),
            categoryCode: clean(dto.categoryCode)
        )
    }

    static func page(
        _ dto: MessagePageDTO,
        category: MessageCategory,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> MessagePage {
        let rawItems = dto.list ?? dto.items ?? dto.cards ?? []
        var items: [MessageItem] = []
        for (index, raw) in rawItems.enumerated() {
            if let mapped = item(raw, category: category, fallbackID: nil) {
                items.append(mapped)
            } else if let fallback = item(raw, category: category, fallbackID: index + 1) {
                items.append(fallback)
            }
        }
        let info = dto.pageInfo ?? dto.pagination
        let total = info?.count ?? dto.total?.value
        let apiPage = info?.cur ?? dto.page?.value
        let rawHasMore = info?.hasNext
            ?? dto.hasNext?.value
            ?? dto.hasMore?.value
        let hasMore: Bool
        if let rawHasMore {
            hasMore = rawHasMore
        } else if let pageCount = info?.pageCount ?? dto.pageCount?.value, let apiPage {
            let current = apiPage == 0 ? requestedPage - 1 : apiPage - 1
            hasMore = current + 1 < pageCount
        } else if let total, total > 0 {
            hasMore = requestedPage * requestedPageSize < total
        } else {
            hasMore = !items.isEmpty && items.count >= requestedPageSize
        }
        return MessagePage(
            items: items,
            page: requestedPage,
            hasMore: hasMore,
            total: total
        )
    }

    private static func clean(_ value: String?) -> String? {
        guard let value else {
            return nil
        }
        let sanitized = MessageTextSanitizer.plainText(value)
        return sanitized.isEmpty ? nil : sanitized
    }
}
