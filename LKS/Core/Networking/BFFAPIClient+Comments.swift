import Foundation

extension BFFAPIClient {
    func bookComments(query: CommentQuery) async throws -> CommentPage {
        let pageSize = clampedPageSize(query.pageSize)
        let page = max(query.page, 1)
        var body: [String: Any] = [
            "book_id": query.bookID,
            "volume_id": volumeID(for: query.scope),
            "chapter_id": 0,
            "view": view(for: query.scope),
            "comment_id": max(query.commentID, 0),
            "page": page,
            "pageSize": pageSize,
            "comment_sort": query.sort.rawValue,
            "rating_filter": query.ratingFilter,
            "include_user_interactions": 1
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let path = "/api/new-content-read/get-book-comments"
        do {
            let data = try await perform(path: path, body: body, retryable: false, baseURL: commentBaseURL)
            let dto = try decode(CommentPageDTO.self, from: data)
            return CommunityMappers.commentPage(dto, requestedPage: page, requestedPageSize: pageSize)
        } catch APIError.cancelled {
            throw APIError.cancelled
        } catch {
            let data = try await perform(path: path, body: body, retryable: true, baseURL: baseURL)
            let dto = try decode(CommentPageDTO.self, from: data)
            return CommunityMappers.commentPage(dto, requestedPage: page, requestedPageSize: pageSize)
        }
    }

    func commentEmojiList() async throws -> [CommentEmoji] {
        let data = try await perform(path: "/api/bff/comment-emoji-list-v1", body: [:], retryable: true)
        let dto = try decode(CommentEmojiListDTO.self, from: data)
        return CommunityMappers.emojis(dto)
    }

    private func volumeID(for scope: CommentScope) -> Int {
        switch scope {
        case .volume(let volumeID): volumeID
        case .book, .rating, .paragraph, .dynamic: 0
        }
    }

    private func view(for scope: CommentScope) -> String {
        switch scope {
        case .rating: "rating"
        case .book, .volume, .paragraph, .dynamic: ""
        }
    }
}
