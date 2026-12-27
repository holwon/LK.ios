import Foundation

enum CommentLink {
    static let siteBaseURL = URL(string: "https://www.lightnovel.fun")!

    static func webURL(bookID: Int, comment: Comment, rootCommentID: Int) -> URL? {
        let resolvedRootID = rootCommentID > 0
            ? rootCommentID
            : (comment.rootCommentID > 0 ? comment.rootCommentID : comment.id)
        let isReply = resolvedRootID != comment.id
        guard var components = URLComponents(
            url: siteBaseURL.appendingPathComponent("book/\(bookID)"),
            resolvingAgainstBaseURL: false
        ) else {
            return nil
        }
        var items = [URLQueryItem(name: "comment_id", value: String(resolvedRootID))]
        if isReply {
            items.append(URLQueryItem(name: "reply_id", value: String(comment.id)))
        }
        components.queryItems = items
        components.fragment = "comment-\(comment.id)"
        return components.url
    }
}
