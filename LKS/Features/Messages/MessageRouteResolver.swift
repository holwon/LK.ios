import Foundation

enum MessageRouteResolver {
    static func route(for item: MessageItem) -> AppRoute? {
        switch item.target {
        case .bookComment(let bookID, let volumeID, let commentID):
            if volumeID > 0 {
                return .reader(
                    target: ReaderTarget(
                        bookID: bookID,
                        bookTitle: item.relatedTitle ?? "阅读",
                        chapterID: nil
                    ),
                    volumeCommentsVolumeID: volumeID,
                    paragraphNo: nil
                )
            }
            if commentID > 0 {
                return .bookDetailComment(bookID: bookID, commentID: commentID)
            }
            return .bookDetail(bookID: bookID)

        case .ratingComment(let bookID, let commentID):
            if commentID > 0 {
                return .bookDetailRatingComment(bookID: bookID, commentID: commentID)
            }
            return .bookDetail(bookID: bookID)

        case .paragraphComment(let bookID, let chapterID, let paragraphNo):
            guard chapterID > 0 else {
                return .bookDetail(bookID: bookID)
            }
            return .reader(
                target: ReaderTarget(
                    bookID: bookID,
                    bookTitle: item.relatedTitle ?? "阅读",
                    chapterID: chapterID
                ),
                volumeCommentsVolumeID: nil,
                paragraphNo: paragraphNo > 0 ? paragraphNo : nil
            )

        case .dynamicComment(let dynamicID, let commentID):
            if commentID > 0 {
                return .dynamicDetailComment(dynamicID: dynamicID, commentID: commentID)
            }
            return .dynamicDetail(dynamicID: dynamicID)

        case .user(let uid):
            return .userProfile(uid: uid)

        case .book(let bookID):
            return .bookDetail(bookID: bookID)

        case .none:
            return nil
        }
    }

    static func opensExternalURL(_ item: MessageItem) -> Bool {
        guard item.category == .system, let url = item.primaryWebURL else {
            return false
        }
        return url.scheme?.lowercased() == "http" || url.scheme?.lowercased() == "https"
    }
}
