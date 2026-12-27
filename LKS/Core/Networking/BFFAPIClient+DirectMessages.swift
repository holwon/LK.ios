import Foundation

extension BFFAPIClient {
    func dmConversations(page: Int, pageSize: Int) async throws -> DMPage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        guard let key = await sessionProvider.securityKey() else {
            return DMPage(items: [], page: uiPage, hasMore: false, total: 0)
        }
        let dto: DMListDTO<DMConversationDTO> = try await fetchDMList(
            path: "/api/bff/dm-conversations-v1",
            extra: [:],
            uiPage: uiPage,
            pageSize: size,
            key: key
        )
        return DMMappers.conversationPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    func dmMessages(peerUID: Int, page: Int, pageSize: Int) async throws -> DMMessagePage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        guard let key = await sessionProvider.securityKey() else {
            return DMMessagePage(items: [], page: uiPage, hasMore: false, total: 0)
        }
        let dto: DMListDTO<DMMessageDTO> = try await fetchDMList(
            path: "/api/bff/dm-messages-v1",
            extra: ["peer_uid": peerUID],
            uiPage: uiPage,
            pageSize: size,
            key: key
        )
        return DMMappers.messagePage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    private func fetchDMList<Item: Decodable & Sendable>(
        path: String,
        extra: [String: Any],
        uiPage: Int,
        pageSize: Int,
        key: String
    ) async throws -> DMListDTO<Item> {
        let sentPage = await dmPaging.requestPage(scope: path, uiPage: uiPage)
        do {
            let dto = try await performDMList(
                path: path,
                extra: extra,
                page: sentPage,
                pageSize: pageSize,
                key: key,
                as: DMListDTO<Item>.self
            )
            let serverPage = dto.pageInfo?.cur ?? dto.pagination?.cur ?? dto.page?.value
            await dmPaging.record(
                scope: path,
                serverPage: serverPage,
                sentPage: sentPage,
                uiPage: uiPage
            )
            return dto
        } catch let error as APIError {
            guard case .business = error,
                  await dmPaging.base(scope: path) == nil,
                  sentPage == 0
            else {
                throw error
            }
            let retryPage = uiPage
            let dto = try await performDMList(
                path: path,
                extra: extra,
                page: retryPage,
                pageSize: pageSize,
                key: key,
                as: DMListDTO<Item>.self
            )
            await dmPaging.markOneBased(scope: path)
            return dto
        }
    }

    private func performDMList<Item: Decodable & Sendable>(
        path: String,
        extra: [String: Any],
        page: Int,
        pageSize: Int,
        key: String,
        as type: DMListDTO<Item>.Type
    ) async throws -> DMListDTO<Item> {
        var body: [String: Any] = [
            "security_key": key,
            "page": page,
            "page_size": pageSize
        ]
        for (field, value) in extra {
            body[field] = value
        }
        let data = try await perform(path: path, body: body, retryable: true)
        return try decode(type, from: data)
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

actor DMPagingState {
    // Site JS/backend versions disagree on whether DM pages start at 0 or 1.
    // Start with the 0-based convention, then lock to whichever base the server
    // reports in page_info.cur / pagination.page. A backend that ignores page=0
    // and returns cur=1 locks us to one-based, so the next UI page requests 2
    // and never duplicates page 1 or skips a page.
    enum Base {
        case zeroBased
        case oneBased
    }

    private var bases: [String: Base] = [:]

    func base(scope: String) -> Base? {
        bases[scope]
    }

    func requestPage(scope: String, uiPage: Int) -> Int {
        switch bases[scope] {
        case .oneBased:
            return max(uiPage, 1)
        case .zeroBased, nil:
            return max(uiPage - 1, 0)
        }
    }

    func record(scope: String, serverPage: Int?, sentPage: Int, uiPage: Int) {
        guard bases[scope] == nil, let serverPage else {
            return
        }
        if serverPage == sentPage {
            bases[scope] = .zeroBased
        } else if serverPage == sentPage + 1, sentPage == uiPage - 1 {
            bases[scope] = .oneBased
        } else if serverPage == uiPage {
            bases[scope] = .oneBased
        } else if serverPage == uiPage - 1 {
            bases[scope] = .zeroBased
        }
    }

    func markOneBased(scope: String) {
        bases[scope] = .oneBased
    }
}
