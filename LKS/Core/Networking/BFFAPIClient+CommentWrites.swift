import Foundation

struct PublishCommentResponseDTO: Decodable, Sendable {
    let commentId: Int?
    let id: Int?
    let comment: CommentDTO?
    let reply: CommentDTO?
    let list: [CommentDTO]?
}

struct LikeCommentResponseDTO: Decodable, Sendable {
    let liked: FlexibleBool?
    let likeCount: Int?
    let stats: CommentStatsDTO?
    let interactionState: CommentInteractionStateDTO?
}

extension BFFAPIClient {
    func publishBookComment(_ draft: CommentDraft) async throws -> PublishedComment {
        var body: [String: Any] = [
            "book_id": draft.bookID,
            "volume_id": volumeID(for: draft.scope),
            "chapter_id": 0,
            "root_comment_id": max(draft.rootCommentID, 0),
            "reply_comment_id": max(draft.replyCommentID, 0),
            "content": draft.content,
            "rating_stars": draft.ratingStars,
            "read_duration_seconds": draft.readDurationSeconds
        ]
        if !draft.mentionUIDs.isEmpty {
            body["mention_uids"] = draft.mentionUIDs
        }
        if let mediaJSON = draft.mediaJSON, !mediaJSON.isEmpty {
            body["media_json"] = mediaJSON
        }
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/discuss/publish-book-comment", body: body, retryable: false)
        let dto = try decode(PublishCommentResponseDTO.self, from: data)
        if let comment = dto.comment ?? dto.list?.first {
            return PublishedComment(
                commentID: positiveID(comment.commentId),
                comment: CommunityMappers.comment(comment)
            )
        }
        if let direct = try? decode(CommentDTO.self, from: data),
           direct.author != nil || direct.content?.value != nil {
            return PublishedComment(
                commentID: positiveID(direct.commentId),
                comment: CommunityMappers.comment(direct)
            )
        }
        return PublishedComment(commentID: positiveID(dto.commentId ?? dto.id), comment: nil)
    }

    func likeBookComment(
        bookID: Int,
        scope: CommentScope,
        commentID: Int,
        like: Bool
    ) async throws -> CommentLikeResult {
        var body: [String: Any] = [
            "book_id": bookID,
            "volume_id": volumeID(for: scope),
            "chapter_id": 0,
            "comment_id": commentID,
            "root_comment_id": 0,
            "act": like ? "like" : "unlike"
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/discuss/like-book-comment", body: body, retryable: false)
        let dto = try decode(LikeCommentResponseDTO.self, from: data)
        return CommentLikeResult(
            liked: dto.liked?.value ?? dto.interactionState?.liked?.value ?? like,
            likeCount: dto.likeCount ?? dto.stats?.likeCount
        )
    }

    func deleteBookComment(
        bookID: Int,
        scope: CommentScope,
        commentID: Int,
        rootCommentID: Int
    ) async throws {
        var body: [String: Any] = [
            "book_id": bookID,
            "volume_id": volumeID(for: scope),
            "chapter_id": 0,
            "comment_id": commentID,
            "root_comment_id": max(rootCommentID, 0)
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(
            path: "/api/new-content-read/delete-book-comment",
            body: body,
            retryable: false
        )
    }

    private func positiveID(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }
}
