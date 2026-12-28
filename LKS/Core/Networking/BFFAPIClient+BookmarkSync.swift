import Foundation

enum BookmarkMappers {
    static func bookmarks(_ dto: ServerBookmarkListDTO, bookID: Int) -> [Bookmark] {
        dto.resolvedItems.compactMap { item -> Bookmark? in
            let chapterID = item.resolvedChapterID
            guard chapterID > 0 else {
                return nil
            }
            return Bookmark(
                id: UUID(),
                bookID: bookID,
                chapterID: chapterID,
                chapterTitle: item.resolvedChapterTitle,
                volumeTitle: "",
                absoluteTextOffset: item.resolvedPosition,
                progressPercent: 0,
                createdAt: item.createdAt?.date ?? item.created_at?.date ?? .now,
                serverID: item.resolvedID,
                label: item.resolvedLabel.isEmpty ? nil : item.resolvedLabel
            )
        }
    }
}

extension BFFAPIClient {
    func bookmarks(bookID: Int) async throws -> [Bookmark] {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let body: [String: Any] = ["security_key": key, "book_id": bookID]
        let data = try await perform(path: "/api/bff/get-bookmarks-v1", body: body, retryable: true)
        let dto = try decode(ServerBookmarkListDTO.self, from: data)
        return BookmarkMappers.bookmarks(dto, bookID: bookID)
    }

    func addBookmark(bookID: Int, chapterID: Int, position: Int, label: String) async throws -> String {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let body: [String: Any] = [
            "security_key": key,
            "book_id": bookID,
            "chapter_id": chapterID,
            "position": Int((Double(position)).rounded()),
            "label": label
        ]
        let data = try await perform(path: "/api/bff/add-bookmark-v1", body: body, retryable: false)
        let dto = try decode(AddedBookmarkDTO.self, from: data)
        guard let identifier = dto.resolvedID else {
            throw APIError.decoding("书签响应缺少标识")
        }
        return identifier
    }

    func deleteBookmark(bookmarkID: String) async throws {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let body: [String: Any] = ["security_key": key, "bookmark_id": bookmarkID]
        _ = try await perform(path: "/api/bff/delete-bookmark-v1", body: body, retryable: false)
    }
}
