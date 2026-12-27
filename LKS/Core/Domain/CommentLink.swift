import Foundation

enum CommentLinkContext: Hashable, Sendable {
    case book(bookID: Int)
    case volume(bookID: Int)
    case rating(bookID: Int)
    case paragraph(bookID: Int, chapterID: Int, paragraphNo: Int)
    case dynamic(dynamicID: Int)
}

enum CommentLink {
    static let siteBaseURL = URL(string: "https://www.lightnovel.fun")!

    static func webURL(bookID: Int, comment: Comment, rootCommentID: Int) -> URL? {
        webURL(context: .book(bookID: bookID), comment: comment, rootCommentID: rootCommentID)
    }

    static func webURL(
        context: CommentLinkContext,
        comment: Comment,
        rootCommentID: Int
    ) -> URL? {
        switch context {
        case .book(let bookID):
            return bookURL(bookID: bookID, comment: comment, rootCommentID: rootCommentID, isRating: false)
        case .volume(let bookID):
            return bookURL(bookID: bookID, comment: comment, rootCommentID: rootCommentID, isRating: false)
        case .rating(let bookID):
            return bookURL(bookID: bookID, comment: comment, rootCommentID: rootCommentID, isRating: true)
        case .paragraph(let bookID, let chapterID, _):
            return url(
                path: "reader/\(bookID)/\(chapterID)",
                queryItems: [],
                fragment: "comment-\(comment.id)"
            )
        case .dynamic(let dynamicID):
            return url(
                path: "activity/\(dynamicID)",
                queryItems: [],
                fragment: "comment-\(comment.id)"
            )
        }
    }

    static func dynamicURL(dynamicID: Int) -> URL? {
        siteBaseURL.appendingPathComponent("activity/\(dynamicID)")
    }

    private static func bookURL(
        bookID: Int,
        comment: Comment,
        rootCommentID: Int,
        isRating: Bool
    ) -> URL? {
        let resolvedRootID = rootCommentID > 0
            ? rootCommentID
            : (comment.rootCommentID > 0 ? comment.rootCommentID : comment.id)
        let isReply = resolvedRootID != comment.id
        var items: [URLQueryItem] = []
        if isRating {
            items.append(URLQueryItem(name: "rating", value: "1"))
        }
        items.append(URLQueryItem(name: "comment_id", value: String(resolvedRootID)))
        if isReply {
            items.append(URLQueryItem(name: "reply_id", value: String(comment.id)))
        }
        return url(
            path: "book/\(bookID)",
            queryItems: items,
            fragment: "comment-\(comment.id)"
        )
    }

    private static func url(
        path: String,
        queryItems: [URLQueryItem],
        fragment: String
    ) -> URL? {
        guard var components = URLComponents(
            url: siteBaseURL.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        ) else {
            return nil
        }
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        components.fragment = fragment
        return components.url
    }
}
