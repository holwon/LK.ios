import Foundation

struct DMListDTO<Item: Decodable & Sendable>: Decodable, Sendable {
    let items: [Item]
    let pageInfo: MessagePageInfoDTO?
    let pagination: MessagePageInfoDTO?
    let page: FlexibleInt?
    let pageSize: FlexibleInt?
    let total: FlexibleInt?
    let hasNext: FlexibleBool?
    let hasMore: FlexibleBool?
    let pageCount: FlexibleInt?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let array = try? container.decode([Item].self) {
            items = array
            pageInfo = nil
            pagination = nil
            page = nil
            pageSize = nil
            total = nil
            hasNext = nil
            hasMore = nil
            pageCount = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = (try? container.decodeIfPresent([Item].self, forKey: .list))
            ?? (try? container.decodeIfPresent([Item].self, forKey: .items))
            ?? (try? container.decodeIfPresent([Item].self, forKey: .cards))
            ?? []
        pageInfo = (try? container.decodeIfPresent(MessagePageInfoDTO.self, forKey: .pageInfo)) ?? nil
        pagination = (try? container.decodeIfPresent(MessagePageInfoDTO.self, forKey: .pagination)) ?? nil
        page = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .page)) ?? nil
        pageSize = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .pageSize)) ?? nil
        total = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .total)) ?? nil
        hasNext = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .hasNext)) ?? nil
        hasMore = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .hasMore)) ?? nil
        pageCount = (try? container.decodeIfPresent(FlexibleInt.self, forKey: .pageCount)) ?? nil
    }

    private enum CodingKeys: String, CodingKey {
        case list, items, cards, pageInfo, pagination
        case page, pageSize, total, hasNext, hasMore, pageCount
    }
}

struct DMConversationDTO: Decodable, Sendable {
    let conversationId: Int?
    let threadId: Int?
    let id: Int?
    let peerUid: Int?
    let user: MessageUserDTO?
    let conversationType: String?
    let canSend: Bool?
    let denyReasonCode: String?
    let lastMessage: String?
    let lastMessageText: String?
    let summary: String?
    let content: String?
    let contentText: String?
    let unreadCount: Int?
    let unread: Int?
    let updatedAt: Date?
    let lastMessageAt: Date?
    let time: Date?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        conversationId = Self.int(container, [.conversationId])
        threadId = Self.int(container, [.threadId])
        id = Self.int(container, [.id])
        peerUid = Self.int(container, [.peerUid])
        user = Self.user(container, [.user, .peer, .peerUser, .userInfo, .sender])
        conversationType = Self.text(container, [.conversationType])
        canSend = Self.bool(container, [.canSend])
        denyReasonCode = Self.text(container, [.denyReasonCode])
        lastMessage = Self.text(container, [.lastMessage])
        lastMessageText = Self.text(container, [.lastMessageText])
        summary = Self.text(container, [.summary])
        content = Self.text(container, [.content])
        contentText = Self.text(container, [.contentText])
        unreadCount = Self.int(container, [.unreadCount])
        unread = Self.int(container, [.unread])
        updatedAt = Self.date(container, [.updatedAt])
        lastMessageAt = Self.date(container, [.lastMessageAt])
        time = Self.date(container, [.time])
    }

    private enum CodingKeys: String, CodingKey {
        case conversationId, threadId, id, peerUid, user, peer, peerUser, userInfo, sender
        case conversationType, canSend, denyReasonCode
        case lastMessage, lastMessageText, summary, content, contentText
        case unreadCount, unread, updatedAt, lastMessageAt, time
    }

    private static func int(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> Int? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleInt.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func bool(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> Bool? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleBool.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func text(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> String? {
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

    private static func date(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> Date? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleDate.self, forKey: key))?.date {
                return value
            }
        }
        return nil
    }

    private static func user(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> MessageUserDTO? {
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

struct DMMessageDTO: Decodable, Sendable {
    let messageId: Int?
    let id: Int?
    let conversationId: Int?
    let threadId: Int?
    let sender: MessageUserDTO?
    let senderUid: Int?
    let fromUid: Int?
    let content: String?
    let contentText: String?
    let body: String?
    let text: String?
    let messageType: String?
    let createdAt: Date?
    let sentAt: Date?
    let time: Date?
    let mine: Bool?
    let isMine: Bool?
    let fromMe: Bool?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        messageId = Self.int(container, [.messageId])
        id = Self.int(container, [.id])
        conversationId = Self.int(container, [.conversationId])
        threadId = Self.int(container, [.threadId])
        sender = Self.user(container, [.sender, .user, .author, .peer])
        senderUid = Self.int(container, [.senderUid, .fromUid])
        fromUid = Self.int(container, [.fromUid])
        content = Self.text(container, [.content])
        contentText = Self.text(container, [.contentText])
        body = Self.text(container, [.body])
        text = Self.text(container, [.text])
        messageType = Self.text(container, [.messageType])
        createdAt = Self.date(container, [.createdAt])
        sentAt = Self.date(container, [.sentAt])
        time = Self.date(container, [.time])
        mine = Self.bool(container, [.mine])
        isMine = Self.bool(container, [.isMine])
        fromMe = Self.bool(container, [.fromMe])
    }

    private enum CodingKeys: String, CodingKey {
        case messageId, id, conversationId, threadId, sender, user, author, peer
        case senderUid, fromUid
        case content, contentText, body, text, messageType
        case createdAt, sentAt, time, mine, isMine, fromMe
    }

    private static func int(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> Int? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleInt.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func bool(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> Bool? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleBool.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func text(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> String? {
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

    private static func date(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> Date? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleDate.self, forKey: key))?.date {
                return value
            }
        }
        return nil
    }

    private static func user(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> MessageUserDTO? {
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

struct DMThreadStateDTO: Decodable, Sendable {
    let canDm: Bool?
    let dmDisabledReason: String?
    let dmDisabledReasonCode: String?
    let conversationId: Int?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        canDm = (try? container.decodeIfPresent(FlexibleBool.self, forKey: .canDm))?.value
        dmDisabledReason = Self.text(container, [.dmDisabledReason])
        dmDisabledReasonCode = Self.text(container, [.dmDisabledReasonCode])
        conversationId = Self.int(container, [.conversationId])
    }

    private enum CodingKeys: String, CodingKey {
        case canDm, dmDisabledReason, dmDisabledReasonCode, conversationId
    }

    private static func int(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> Int? {
        for key in keys {
            if let value = (try? container.decodeIfPresent(FlexibleInt.self, forKey: key))?.value {
                return value
            }
        }
        return nil
    }

    private static func text(_ container: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) -> String? {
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
}

struct DMSendEnvelopeDTO: Decodable, Sendable {
    let message: FlexibleObject<DMMessageDTO>?
}

enum DMMappers {
    static func conversation(_ dto: DMConversationDTO) -> DMConversation? {
        let conversationID = dto.conversationId ?? dto.threadId ?? dto.id ?? 0
        let peerUID = dto.peerUid ?? dto.user?.uid ?? 0
        guard peerUID > 0 else {
            return nil
        }
        let denyCode = clean(dto.denyReasonCode)
        let canSend = dto.canSend ?? (denyCode == nil)
        let peer = author(dto.user, peerUID: peerUID, canSend: canSend)
        let lastMessage = sanitize(
            dto.lastMessage
                ?? dto.lastMessageText
                ?? dto.summary
                ?? dto.content
                ?? dto.contentText
        )
        return DMConversation(
            conversationID: conversationID,
            peerUID: peerUID,
            peer: peer,
            conversationType: clean(dto.conversationType),
            canSend: canSend,
            denyReasonCode: denyCode,
            lastMessage: lastMessage,
            unreadCount: max(dto.unreadCount ?? dto.unread ?? 0, 0),
            time: dto.updatedAt ?? dto.lastMessageAt ?? dto.time
        )
    }

    static func message(_ dto: DMMessageDTO) -> DMMessage? {
        let identifier = dto.messageId ?? dto.id ?? 0
        guard identifier > 0 else {
            return nil
        }
        let content = sanitize(dto.content ?? dto.contentText ?? dto.body ?? dto.text)
        guard !content.isEmpty else {
            return nil
        }
        let senderUID = dto.sender?.uid ?? dto.senderUid ?? dto.fromUid ?? 0
        let isMine = dto.mine ?? dto.isMine ?? dto.fromMe ?? false
        return DMMessage(
            id: identifier,
            conversationID: dto.conversationId ?? dto.threadId,
            senderUID: senderUID,
            content: content,
            time: dto.createdAt ?? dto.sentAt ?? dto.time,
            isMine: isMine,
            messageType: clean(dto.messageType)
        )
    }

    static func conversationPage(
        _ dto: DMListDTO<DMConversationDTO>,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> DMPage {
        let items = dto.items.compactMap(conversation)
        let info = dto.pageInfo ?? dto.pagination
        let total = info?.count ?? dto.total?.value
        return DMPage(
            items: items,
            page: requestedPage,
            hasMore: hasMore(
                info: info,
                rawPage: dto.page?.value,
                rawPageCount: dto.pageCount?.value,
                rawHasNext: dto.hasNext?.value ?? dto.hasMore?.value,
                total: total,
                itemCount: items.count,
                requestedPage: requestedPage,
                requestedPageSize: requestedPageSize
            ),
            total: total
        )
    }

    static func messagePage(
        _ dto: DMListDTO<DMMessageDTO>,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> DMMessagePage {
        let rawItems = dto.items.compactMap(message)
        let items = rawItems.sorted(by: messageOrder)
        let info = dto.pageInfo ?? dto.pagination
        let total = info?.count ?? dto.total?.value
        return DMMessagePage(
            items: items,
            page: requestedPage,
            hasMore: hasMore(
                info: info,
                rawPage: dto.page?.value,
                rawPageCount: dto.pageCount?.value,
                rawHasNext: dto.hasNext?.value ?? dto.hasMore?.value,
                total: total,
                itemCount: items.count,
                requestedPage: requestedPage,
                requestedPageSize: requestedPageSize
            ),
            total: total
        )
    }

    static func threadState(_ dto: DMThreadStateDTO) -> DMThreadState {
        DMThreadState(
            canDM: dto.canDm ?? false,
            disabledReason: clean(dto.dmDisabledReason),
            disabledReasonCode: clean(dto.dmDisabledReasonCode),
            conversationID: dto.conversationId
        )
    }

    static func sentMessage(from data: Data) -> DMMessage? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        if let envelope = try? decoder.decode(DMSendEnvelopeDTO.self, from: data),
           let dto = envelope.message?.value,
           let message = message(dto) {
            return message
        }
        if let dto = try? decoder.decode(DMMessageDTO.self, from: data),
           let message = message(dto) {
            return message
        }
        return nil
    }

    static func messageOrder(_ lhs: DMMessage, _ rhs: DMMessage) -> Bool {
        if let left = lhs.time, let right = rhs.time, left != right {
            return left < right
        }
        return lhs.id < rhs.id
    }

    private static func author(_ dto: MessageUserDTO?, peerUID: Int, canSend: Bool) -> CommentAuthor {
        CommentAuthor(
            uid: peerUID,
            nickname: dto?.nickname ?? "",
            avatarURL: CommunityMappers.url(dto?.avatar),
            levelName: dto?.levelName,
            level: dto?.level,
            medals: dto?.medals ?? [],
            followed: dto?.followed ?? false,
            canDM: canSend,
            dmDisabledReason: dto?.dmDisabledReason
        )
    }

    private static func hasMore(
        info: MessagePageInfoDTO?,
        rawPage: Int?,
        rawPageCount: Int?,
        rawHasNext: Bool?,
        total: Int?,
        itemCount: Int,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> Bool {
        if let rawHasNext {
            return rawHasNext
        }
        if let infoHasNext = info?.hasNext {
            return infoHasNext
        }
        if let pageCount = info?.pageCount ?? rawPageCount,
           let apiPage = info?.cur ?? rawPage {
            let current = apiPage == 0 ? requestedPage - 1 : apiPage - 1
            return current + 1 < pageCount
        }
        if let total, total > 0 {
            return requestedPage * requestedPageSize < total
        }
        return itemCount > 0 && itemCount >= requestedPageSize
    }

    private static func sanitize(_ value: String?) -> String {
        guard let value else {
            return ""
        }
        return MessageTextSanitizer.plainText(value)
    }

    private static func clean(_ value: String?) -> String? {
        guard let value else {
            return nil
        }
        let trimmed = MessageTextSanitizer.plainText(value)
        return trimmed.isEmpty ? nil : trimmed
    }
}
