import Foundation

struct DynamicCommentPageDTO: Decodable, Sendable {
    let list: [CommentDTO]?
    let items: [CommentDTO]?
    let comments: [CommentDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?
    let page: FlexibleInt?
    let pageSize: FlexibleInt?
    let total: FlexibleInt?
    let hasMore: FlexibleBool?
    let hasNext: FlexibleBool?
    let nextCursor: FlexibleString?
    let cursor: FlexibleString?
    let rootComment: FlexibleObject<CommentDTO>?
}

struct DynamicLikeResponseDTO: Decodable, Sendable {
    let liked: FlexibleBool?
    let isLiked: FlexibleBool?
    let likeCount: FlexibleInt?
    let likes: FlexibleInt?
    let stats: DynamicStatsDTO?
    let interactionState: DynamicInteractionStateDTO?
}

struct DynamicFavoriteResponseDTO: Decodable, Sendable {
    let favorited: FlexibleBool?
    let isFavorited: FlexibleBool?
    let favoriteCount: FlexibleInt?
    let favorites: FlexibleInt?
    let stats: DynamicStatsDTO?
    let interactionState: DynamicInteractionStateDTO?
}

extension DynamicMappers {
    static func dynamicCommentPage(
        _ dto: DynamicCommentPageDTO,
        requestedPage: Int,
        requestedPageSize: Int
    ) -> DynamicCommentPage {
        let rawItems = dto.list ?? dto.items ?? dto.comments ?? []
        let items = rawItems.map { CommunityMappers.comment($0) }
        let page = max(dto.page?.value ?? dto.pageInfo?.cur ?? dto.pagination?.page ?? requestedPage, 1)
        let pageSize = dto.pageSize?.value ?? dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let total = dto.total?.value ?? dto.pageInfo?.count ?? dto.pagination?.total

        let hasMore: Bool
        if let value = dto.hasMore?.value {
            hasMore = value
        } else if let value = dto.hasNext?.value {
            hasMore = value
        } else if let value = dto.pageInfo?.hasNext?.value {
            hasMore = value
        } else if let pageCount = dto.pagination?.pageCount {
            hasMore = page < pageCount
        } else if let total, pageSize > 0 {
            hasMore = page * pageSize < total
        } else {
            hasMore = !items.isEmpty && items.count >= pageSize
        }

        let nextCursor = [
            dto.nextCursor?.value,
            dto.cursor?.value,
            dto.pageInfo?.nextCursor?.value
        ]
        .compactMap { value -> String? in
            guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
                return nil
            }
            return trimmed
        }
        .first

        return DynamicCommentPage(
            items: items,
            page: page,
            hasMore: hasMore,
            total: total,
            nextCursor: nextCursor,
            rootComment: dto.rootComment?.value.map { CommunityMappers.comment($0) }
        )
    }
}
