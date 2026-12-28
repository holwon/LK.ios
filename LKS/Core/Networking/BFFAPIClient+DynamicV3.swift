import Foundation

extension BFFAPIClient {
    func submitPollVote(dynamicID: Int, optionIDs: [String], requestID: String) async throws -> (item: DynamicItem?, poll: DynamicPoll?) {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let body: [String: Any] = [
            "security_key": key,
            "dynamic_id": dynamicID,
            "option_ids": optionIDs,
            "request_id": requestID
        ]
        let data = try await perform(path: "/api/dynamic/submit-poll-vote-v1", body: body, retryable: false)
        let dto = try decode(SubmitPollVoteResponseDTO.self, from: data)
        return ProfileMappers.pollVote(dto)
    }

    func publishRepost(_ draft: RepostDraft) async throws -> RepostResult {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        var body: [String: Any] = [
            "security_key": key,
            "quote_dynamic_id": draft.quoteDynamicID,
            "content": draft.content,
            "feed_scope": "follow",
            "request_id": draft.requestID
        ]
        if !draft.topicTags.isEmpty {
            body["topic_tags"] = draft.topicTags
        }
        let data = try await perform(path: "/api/dynamic/publish-repost-v1", body: body, retryable: false)
        let dto = try decode(PublishRepostResponseDTO.self, from: data)
        return ProfileMappers.repostResult(dto)
    }

    func hotSearch() async throws -> [HotSearchItem] {
        let data = try await perform(path: "/api/dynamic/hot-search-v1", body: [:], retryable: true)
        let envelope = try? decode(HotSearchEnvelopeDTO.self, from: data)
        let rawItems = envelope?.resolvedItems
            ?? (try? decode([HotSearchItemDTO].self, from: data))
            ?? []
        var seen = Set<String>()
        return rawItems.compactMap { item in
            let title = item.resolvedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, seen.insert(title).inserted else {
                return nil
            }
            return HotSearchItem(
                id: "\(seen.count)-\(title)",
                title: title,
                badge: item.resolvedBadge,
                url: item.resolvedURL
            )
        }
    }
}
