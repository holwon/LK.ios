import Foundation

extension BFFAPIClient {
    func dynamicFeed(tab: DynamicFeedTab, cursor: String?, page: Int, pageSize: Int) async throws -> DynamicPage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        var body: [String: Any] = [
            "tab": tab.rawValue,
            "cursor": cursor ?? "",
            "page": uiPage,
            "page_size": size,
            "pageSize": size
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/dynamic/get-feed-v1", body: body, retryable: true)
        let dto = try decode(DynamicPageDTO.self, from: data)
        return DynamicMappers.dynamicPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    func dynamicDetail(dynamicID: Int) async throws -> DynamicItem {
        var body: [String: Any] = ["dynamic_id": dynamicID]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/dynamic/get-detail-v1", body: body, retryable: true)
        if let envelope = try? decode(DynamicDetailEnvelopeDTO.self, from: data),
           let item = DynamicMappers.dynamicDetail(envelope) {
            return item
        }
        let direct = try decode(DynamicItemDTO.self, from: data)
        guard let item = DynamicMappers.dynamicItem(direct) else {
            throw APIError.decoding("动态数据缺失")
        }
        return item
    }

    func dynamicUnread() async throws -> DynamicUnread {
        guard let key = await sessionProvider.securityKey() else {
            return .zero
        }
        let data = try await perform(
            path: "/api/dynamic/get-unread-v1",
            body: ["security_key": key],
            retryable: true
        )
        let dto = try decode(DynamicUnreadDTO.self, from: data)
        return DynamicMappers.dynamicUnread(dto)
    }

    func markDynamicRead(tab: DynamicFeedTab, lastReadDynamicID: Int, lastReadFeedTime: String) async throws {
        guard let key = await sessionProvider.securityKey() else {
            return
        }
        let body: [String: Any] = [
            "tab": tab.rawValue,
            "last_read_dynamic_id": lastReadDynamicID,
            "last_read_feed_time": lastReadFeedTime,
            "security_key": key
        ]
        _ = try await perform(path: "/api/dynamic/mark-read-v1", body: body, retryable: false)
    }
}
