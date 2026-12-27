import Foundation

struct DMConversation: Identifiable, Hashable, Sendable {
    let conversationID: Int
    let peerUID: Int
    let peer: CommentAuthor
    let conversationType: String?
    let canSend: Bool
    let denyReasonCode: String?
    let lastMessage: String
    let unreadCount: Int
    let time: Date?

    var id: Int {
        conversationID > 0 ? conversationID : peerUID
    }

    var displayName: String {
        let nickname = peer.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return nickname.isEmpty ? "用户 \(peerUID)" : nickname
    }

    var avatarURL: URL? {
        peer.avatarURL
    }

    init(
        conversationID: Int,
        peerUID: Int,
        peer: CommentAuthor? = nil,
        conversationType: String? = nil,
        canSend: Bool = true,
        denyReasonCode: String? = nil,
        lastMessage: String = "",
        unreadCount: Int = 0,
        time: Date? = nil
    ) {
        self.conversationID = max(conversationID, 0)
        self.peerUID = peerUID
        self.peer = peer ?? CommentAuthor(
            uid: peerUID,
            nickname: "",
            avatarURL: nil,
            levelName: nil,
            level: nil,
            medals: [],
            followed: false,
            canDM: canSend,
            dmDisabledReason: nil
        )
        self.conversationType = conversationType
        self.canSend = canSend
        self.denyReasonCode = denyReasonCode
        self.lastMessage = lastMessage
        self.unreadCount = max(unreadCount, 0)
        self.time = time
    }

    func markingRead() -> DMConversation {
        guard unreadCount > 0 else {
            return self
        }
        return DMConversation(
            conversationID: conversationID,
            peerUID: peerUID,
            peer: peer,
            conversationType: conversationType,
            canSend: canSend,
            denyReasonCode: denyReasonCode,
            lastMessage: lastMessage,
            unreadCount: 0,
            time: time
        )
    }
}

struct DMMessage: Identifiable, Hashable, Sendable {
    let id: Int
    let conversationID: Int?
    let senderUID: Int
    let content: String
    let time: Date?
    let isMine: Bool
    let messageType: String?

    init(
        id: Int,
        conversationID: Int? = nil,
        senderUID: Int = 0,
        content: String,
        time: Date? = nil,
        isMine: Bool = false,
        messageType: String? = nil
    ) {
        self.id = id
        self.conversationID = conversationID
        self.senderUID = senderUID
        self.content = content
        self.time = time
        self.isMine = isMine
        self.messageType = messageType
    }

    func resolvingMine(currentUID: Int?) -> DMMessage {
        guard !isMine, let currentUID, currentUID > 0, senderUID == currentUID else {
            return self
        }
        return markingMine()
    }

    func markingMine() -> DMMessage {
        guard !isMine else {
            return self
        }
        return DMMessage(
            id: id,
            conversationID: conversationID,
            senderUID: senderUID,
            content: content,
            time: time,
            isMine: true,
            messageType: messageType
        )
    }
}

struct DMThreadState: Hashable, Sendable {
    let canDM: Bool
    let disabledReason: String?
    let disabledReasonCode: String?
    let conversationID: Int?

    var resolvedDisabledReason: String {
        let trimmed = disabledReason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "对方暂时无法接收私信" : trimmed
    }
}

struct DMPage: Hashable, Sendable {
    let items: [DMConversation]
    let page: Int
    let hasMore: Bool
    let total: Int?

    init(items: [DMConversation], page: Int, hasMore: Bool, total: Int? = nil) {
        self.items = items
        self.page = page
        self.hasMore = hasMore
        self.total = total
    }
}

struct DMMessagePage: Hashable, Sendable {
    let items: [DMMessage]
    let page: Int
    let hasMore: Bool
    let total: Int?

    init(items: [DMMessage], page: Int, hasMore: Bool, total: Int? = nil) {
        self.items = items
        self.page = page
        self.hasMore = hasMore
        self.total = total
    }
}
