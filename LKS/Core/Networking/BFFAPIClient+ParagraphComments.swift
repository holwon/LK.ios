import Foundation

extension BFFAPIClient {
    func paragraphComments(_ query: ParagraphCommentQuery) async throws -> ParagraphCommentPage {
        let pageSize = clampedPageSize(query.pageSize)
        let page = max(query.page, 1)
        var body = locatorBody(query.locator)
        body["page"] = page
        body["pageSize"] = pageSize
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        return try await fetchParagraphCommentPage(
            path: "/api/new-content-read/get-paragraph-comments",
            body: body,
            requestedPage: page,
            requestedPageSize: pageSize
        )
    }

    func paragraphCommentReplies(_ query: ParagraphCommentReplyQuery) async throws -> ParagraphCommentPage {
        let pageSize = clampedPageSize(query.pageSize)
        let page = max(query.page, 1)
        var body = locatorBody(query.locator)
        body["comment_id"] = query.commentID
        body["page"] = page
        body["pageSize"] = pageSize
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        return try await fetchParagraphCommentPage(
            path: "/api/new-content-read/get-paragraph-comment-replies",
            body: body,
            requestedPage: page,
            requestedPageSize: pageSize
        )
    }

    func publishParagraphComment(_ draft: ParagraphCommentDraft) async throws -> PublishedComment {
        var body = locatorBody(draft.locator)
        body["paragraph_excerpt"] = draft.excerpt
        body["content"] = draft.content
        body["mention_uids"] = draft.mentionUIDs
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(
            path: "/api/new-content-read/publish-paragraph-comment",
            body: body,
            retryable: false
        )
        return try decodePublishedComment(from: data)
    }

    func publishParagraphCommentReply(_ draft: ParagraphCommentReplyDraft) async throws -> PublishedComment {
        var body = locatorBody(draft.locator)
        body["comment_id"] = draft.rootCommentID
        body["reply_comment_id"] = max(draft.replyToCommentID, 0)
        body["content"] = draft.content
        body["mention_uids"] = draft.mentionUIDs
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(
            path: "/api/new-content-read/publish-paragraph-comment-reply",
            body: body,
            retryable: false
        )
        return try decodePublishedComment(from: data)
    }

    func toggleParagraphCommentVote(_ vote: ParagraphCommentVote) async throws -> CommentLikeResult {
        var body = locatorBody(vote.locator)
        body["comment_id"] = vote.commentID
        body["reply_comment_id"] = max(vote.replyToCommentID, 0)
        body["act"] = vote.like ? "like" : "unlike"
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(
            path: "/api/new-content-read/toggle-paragraph-comment-vote",
            body: body,
            retryable: false
        )
        let dto = try decode(LikeCommentResponseDTO.self, from: data)
        return CommentLikeResult(
            liked: dto.liked?.value ?? dto.interactionState?.liked?.value ?? vote.like,
            likeCount: dto.likeCount ?? dto.stats?.likeCount
        )
    }

    func deleteParagraphComment(_ request: ParagraphCommentDeleteRequest) async throws {
        var body = locatorBody(request.locator)
        body["comment_id"] = request.commentID
        body["reply_comment_id"] = max(request.replyToCommentID, 0)
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(
            path: "/api/new-content-read/delete-paragraph-comment",
            body: body,
            retryable: false
        )
    }

    private func fetchParagraphCommentPage(
        path: String,
        body: [String: Any],
        requestedPage: Int,
        requestedPageSize: Int
    ) async throws -> ParagraphCommentPage {
        do {
            let data = try await perform(path: path, body: body, retryable: false, baseURL: commentBaseURL)
            let dto = try decode(CommentPageDTO.self, from: data)
            return CommunityMappers.paragraphCommentPage(
                dto,
                requestedPage: requestedPage,
                requestedPageSize: requestedPageSize
            )
        } catch APIError.cancelled {
            throw APIError.cancelled
        } catch {
            let data = try await perform(path: path, body: body, retryable: true, baseURL: baseURL)
            let dto = try decode(CommentPageDTO.self, from: data)
            return CommunityMappers.paragraphCommentPage(
                dto,
                requestedPage: requestedPage,
                requestedPageSize: requestedPageSize
            )
        }
    }

    private func locatorBody(_ locator: ParagraphCommentLocator) -> [String: Any] {
        [
            "book_id": locator.bookID,
            "chapter_id": locator.chapterID,
            "body_version": locator.bodyVersion,
            "paragraph_no": locator.paragraphNo,
            "paragraph_hash": locator.paragraphHash
        ]
    }

    private func decodePublishedComment(from data: Data) throws -> PublishedComment {
        try throwIfMismatchPayload(data)
        let dto = try decode(PublishCommentResponseDTO.self, from: data)
        if let comment = dto.comment ?? dto.list?.first {
            return PublishedComment(
                commentID: nonNegativeID(comment.commentId),
                comment: CommunityMappers.comment(comment)
            )
        }
        if let direct = try? decode(CommentDTO.self, from: data),
           direct.author != nil || direct.content?.value != nil {
            return PublishedComment(
                commentID: nonNegativeID(direct.commentId),
                comment: CommunityMappers.comment(direct)
            )
        }
        return PublishedComment(commentID: nonNegativeID(dto.commentId ?? dto.id), comment: nil)
    }

    private func nonNegativeID(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }

    private func throwIfMismatchPayload(_ data: Data) throws {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        for key in ["error", "error_code", "message", "reason"] {
            if let value = object[key] as? String,
               value.lowercased().contains("paragraph_hash_mismatch") {
                throw APIError.business(code: 0, message: value)
            }
        }
    }
}
