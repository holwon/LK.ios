import Foundation

extension BFFAPIClient {
    func dmConversations(page: Int, pageSize: Int) async throws -> DMPage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        guard let key = await sessionProvider.securityKey() else {
            return DMPage(items: [], page: uiPage, hasMore: false, total: 0)
        }
        let data = try await perform(
            path: "/api/bff/dm-conversations-v1",
            body: [
                "security_key": key,
                "page": uiPage - 1,
                "page_size": size
            ],
            retryable: true
        )
        let dto = try decode(DMListDTO<DMConversationDTO>.self, from: data)
        return DMMappers.conversationPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    func dmMessages(peerUID: Int, page: Int, pageSize: Int) async throws -> DMMessagePage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        guard let key = await sessionProvider.securityKey() else {
            return DMMessagePage(items: [], page: uiPage, hasMore: false, total: 0)
        }
        let data = try await perform(
            path: "/api/bff/dm-messages-v1",
            body: [
                "security_key": key,
                "peer_uid": peerUID,
                "page": uiPage - 1,
                "page_size": size
            ],
            retryable: true
        )
        let dto = try decode(DMListDTO<DMMessageDTO>.self, from: data)
        return DMMappers.messagePage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    func sendDM(peerUID: Int, content: String) async throws -> DMMessage? {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let now = Date()
        let timestamp = Int(now.timeIntervalSince1970)
        let clientMessageID = "\(Int(now.timeIntervalSince1970 * 1000))-\(Self.dmRandomString(length: 8))"
        let data = try await perform(
            path: "/api/bff/dm-send-v1",
            body: [
                "security_key": key,
                "peer_uid": peerUID,
                "content_text": content,
                "ts": timestamp,
                "nonce": Self.dmRandomString(length: 16),
                "client_msg_id": clientMessageID
            ],
            retryable: false
        )
        return DMMappers.sentMessage(from: data)
    }

    func markDMRead() async throws {
        guard let key = await sessionProvider.securityKey() else {
            return
        }
        _ = try await perform(
            path: "/api/bff/dm-mark-read-v1",
            body: [
                "security_key": key,
                "ts": Int(Date().timeIntervalSince1970),
                "nonce": Self.dmRandomString(length: 16)
            ],
            retryable: false
        )
    }

    func dmThreadState(peerUID: Int) async throws -> DMThreadState {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let data = try await perform(
            path: "/api/bff/dm-thread-state-v1",
            body: [
                "security_key": key,
                "peer_uid": peerUID,
                "conversation_id": 0
            ],
            retryable: true
        )
        let dto = try decode(DMThreadStateDTO.self, from: data)
        return DMMappers.threadState(dto)
    }

    private static func dmRandomString(length: Int) -> String {
        let characters = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<length).map { _ in characters.randomElement() ?? "a" })
    }
}
