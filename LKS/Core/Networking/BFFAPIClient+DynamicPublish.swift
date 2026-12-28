import Foundation

struct DynamicTopicTagListDTO: Decodable, Sendable {
    let list: DynamicTopicListDTO?
    let items: DynamicTopicListDTO?
}

struct DynamicPublishResponseDTO: Decodable, Sendable {
    let dynamic: DynamicItemDTO?
    let detail: DynamicItemDTO?
    let item: DynamicItemDTO?
    let dynamicId: FlexibleInt?
    let id: FlexibleInt?
}

extension BFFAPIClient {
    func dynamicTopicTags(query: String, limit: Int) async throws -> [TopicTag] {
        let body: [String: Any] = [
            "q": query.trimmingCharacters(in: .whitespacesAndNewlines),
            "limit": min(max(limit, 1), 100)
        ]
        let data = try await perform(path: "/api/dynamic/get-topic-tags-v1", body: body, retryable: true)
        let rawItems: [DynamicTopicDTO]
        if let response = try? decode(DynamicTopicTagListDTO.self, from: data) {
            rawItems = response.list?.items ?? response.items?.items ?? []
        } else {
            rawItems = try decode(DynamicTopicListDTO.self, from: data).items
        }
        var seen = Set<String>()
        return rawItems.compactMap { dto in
            guard let name = dto.resolvedName?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty,
                  seen.insert(name).inserted
            else {
                return nil
            }
            return TopicTag(id: dto.resolvedID ?? name, name: name)
        }
    }

    func publishShortPost(_ draft: DynamicPublishDraft) async throws -> PublishedDynamic {
        var body: [String: Any] = [
            "title": draft.title,
            "summary": draft.content,
            "content": draft.content,
            "media_json": draft.mediaJSON ?? "[]",
            "target_type": draft.quoteBook == nil ? "" : "book",
            "feed_scope": "follow",
            "visibility": "public",
            "request_id": draft.requestID
        ]
        if let book = draft.quoteBook {
            body["target_id"] = book.bookID
            body["extension"] = [
                "quote_book": [
                    "book_id": book.bookID,
                    "title": book.title,
                    "cover_url": book.coverURL?.absoluteString ?? "",
                    "summary": book.summary
                ]
            ]
        }
        if !draft.topicTags.isEmpty {
            body["topic_tags"] = draft.topicTags
        }
        if let poll = draft.poll {
            body["poll_json"] = poll.encodedJSON
        }
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/dynamic/publish-short-post-v1", body: body, retryable: false)
        let dto = try decode(DynamicPublishResponseDTO.self, from: data)
        let rawItem = dto.dynamic ?? dto.detail ?? dto.item
        if let rawItem, let item = DynamicMappers.dynamicItem(rawItem) {
            return PublishedDynamic(dynamicID: item.id, item: item)
        }
        if let dynamicID = dto.dynamicId?.value ?? dto.id?.value, dynamicID > 0 {
            return PublishedDynamic(dynamicID: dynamicID, item: nil)
        }
        throw APIError.decoding("发布结果缺少动态数据")
    }
}
