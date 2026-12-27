import Foundation

enum CommentAction: Hashable, Sendable {
    case reply
    case like
    case copyLink
    case openWeb
    case delete
    case report
}

enum CommentActions {
    static func available(
        for comment: Comment,
        showsReport: Bool,
        showsWebActions: Bool = true
    ) -> [CommentAction] {
        var actions: [CommentAction] = [.reply, .like]
        if showsWebActions {
            actions.append(.copyLink)
            actions.append(.openWeb)
        }
        if comment.isMine {
            actions.append(.delete)
        }
        if showsReport {
            actions.append(.report)
        }
        return actions
    }
}
