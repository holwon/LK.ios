import Foundation

extension BFFAPIClient {
    func dynamicComments(_ query: DynamicCommentQuery) async throws -> DynamicCommentPage {
        let size = clampedPageSize(query.pageSize)
        let uiPage = max(query.page, 1)
        var body: [String: Any] = [
            "dynamic_id": query.dynamicID,
            "comment_id": max(query.commentID, 0),
            "cursor": query.cursor ?? "",
            "sort": query.sort.rawValue,
            "page_size": size,
            "pageSize": size
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/dynamic/get-comments-v1", body: body, retryable: true)
        let dto = try decode(DynamicCommentPageDTO.self, from: data)
        return DynamicMappers.dynamicCommentPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    func publishDynamicComment(_ draft: DynamicCommentDraft) async throws -> PublishedComment {
        var body: [String: Any] = [
            "dynamic_id": draft.dynamicID,
            "content": draft.content,
            "reply_comment_id": max(draft.replyCommentID, 0),
            "media_json": draft.mediaJSON ?? "[]"
        ]
        if !draft.mentionUIDs.isEmpty {
            body["mention_uids"] = draft.mentionUIDs
        }
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/dynamic/publish-comment-v1", body: body, retryable: false)
        let dto = try decode(PublishCommentResponseDTO.self, from: data)
        if let comment = dto.comment ?? dto.reply ?? dto.list?.first {
            return PublishedComment(
                commentID: dynamicCommentID(comment),
                comment: CommunityMappers.comment(comment)
            )
        }
        if let direct = try? decode(CommentDTO.self, from: data),
           direct.author != nil || direct.user != nil || direct.content?.value != nil {
            return PublishedComment(
                commentID: dynamicCommentID(direct),
                comment: CommunityMappers.comment(direct)
            )
        }
        return PublishedComment(commentID: dynamicPositiveID(dto.commentId ?? dto.id), comment: nil)
    }

    func toggleDynamicLike(dynamicID: Int, like: Bool) async throws -> DynamicLikeResult {
        var body: [String: Any] = [
            "dynamic_id": dynamicID,
            "act": like ? "like" : "unlike"
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/dynamic/toggle-like-v1", body: body, retryable: false)
        let dto = try decode(DynamicLikeResponseDTO.self, from: data)
        return DynamicLikeResult(
            liked: dto.liked?.value
                ?? dto.isLiked?.value
                ?? dto.interactionState?.liked?.value
                ?? like,
            likeCount: dto.likeCount?.value ?? dto.likes?.value ?? dto.stats?.likeCount?.value
        )
    }

    func toggleDynamicFavorite(dynamicID: Int, favorite: Bool) async throws -> DynamicFavoriteResult {
        var body: [String: Any] = [
            "dynamic_id": dynamicID,
            "act": favorite ? "favorite" : "unfavorite"
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/dynamic/toggle-favorite-v1", body: body, retryable: false)
        let dto = try decode(DynamicFavoriteResponseDTO.self, from: data)
        return DynamicFavoriteResult(
            favorited: dto.favorited?.value
                ?? dto.isFavorited?.value
                ?? dto.interactionState?.favorited?.value
                ?? favorite,
            favoriteCount: dto.favoriteCount?.value
                ?? dto.favorites?.value
                ?? dto.stats?.favoriteCount?.value
        )
    }

    func toggleDynamicCommentVote(dynamicID: Int, commentID: Int, like: Bool) async throws -> CommentLikeResult {
        var body: [String: Any] = [
            "dynamic_id": dynamicID,
            "comment_id": commentID,
            "act": like ? "like" : "unlike"
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(
            path: "/api/dynamic/toggle-comment-vote-v1",
            body: body,
            retryable: false
        )
        let dto = try decode(DynamicLikeResponseDTO.self, from: data)
        return CommentLikeResult(
            liked: dto.liked?.value
                ?? dto.isLiked?.value
                ?? dto.interactionState?.liked?.value
                ?? like,
            likeCount: dto.likeCount?.value ?? dto.likes?.value ?? dto.stats?.likeCount?.value
        )
    }

    func deleteDynamicComment(dynamicID: Int, commentID: Int) async throws {
        var body: [String: Any] = [
            "dynamic_id": dynamicID,
            "comment_id": commentID
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(path: "/api/dynamic/delete-comment-v1", body: body, retryable: false)
    }

    func deleteDynamic(dynamicID: Int) async throws {
        var body: [String: Any] = ["dynamic_id": dynamicID]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(path: "/api/dynamic/delete-dynamic-v1", body: body, retryable: false)
    }

    private func dynamicCommentID(_ dto: CommentDTO) -> Int? {
        dynamicPositiveID(
            dto.commentId
                ?? dto.tid?.value
                ?? dto.rid?.value
                ?? dto.replyId?.value
                ?? dto.id?.value
        )
    }

    private func dynamicPositiveID(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }
}
