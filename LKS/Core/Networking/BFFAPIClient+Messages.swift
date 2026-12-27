import Foundation

extension BFFAPIClient {
    func messageUnreadSummary() async throws -> MessageSummary {
        guard let key = await sessionProvider.securityKey() else {
            return .zero
        }
        let data = try await perform(
            path: "/api/bff/message-unread-v1",
            body: ["security_key": key],
            retryable: true
        )
        let dto = try decode(MessageSummaryDTO.self, from: data)
        return MessageMappers.summary(dto)
    }

    func messageList(category: MessageCategory, page: Int, pageSize: Int) async throws -> MessagePage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        guard let key = await sessionProvider.securityKey(), let path = category.listPath else {
            return MessagePage(items: [], page: uiPage, hasMore: false, total: 0)
        }
        var body: [String: Any] = [
            "security_key": key,
            "page": uiPage - 1,
            "page_size": size
        ]
        if let filter = category.mentionFilter {
            body["filter"] = filter
        }
        let data = try await perform(path: path, body: body, retryable: true)
        let dto = try decode(MessagePageDTO.self, from: data)
        return MessageMappers.page(
            dto,
            category: category,
            requestedPage: uiPage,
            requestedPageSize: size
        )
    }

    func markMessagesRead(scope: MessageReadScope) async throws {
        guard let key = await sessionProvider.securityKey() else {
            return
        }
        if case .category(.dm) = scope {
            return
        }
        var body: [String: Any] = [
            "security_key": key,
            "scope": scope.queryValue,
            "ts": Int(Date().timeIntervalSince1970),
            "nonce": Self.makeNonce()
        ]
        if let category = scope.category {
            body["category"] = category.rawValue
        }
        _ = try await perform(
            path: "/api/bff/message-mark-read-v1",
            body: body,
            retryable: false
        )
    }

    private static func makeNonce() -> String {
        let characters = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<16).compactMap { _ in characters.randomElement() })
    }
}
