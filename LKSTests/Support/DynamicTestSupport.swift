import Foundation
@testable import LKS

func makeAuthor(uid: Int = 7, nickname: String = "用户7") -> CommentAuthor {
    CommentAuthor(
        uid: uid,
        nickname: nickname,
        avatarURL: nil,
        levelName: nil,
        level: nil,
        medals: [],
        followed: false,
        canDM: false,
        dmDisabledReason: nil
    )
}

func makeDynamic(
    _ id: Int,
    content: String? = nil,
    media: [DynamicMedia] = [],
    topics: [TopicTag] = [],
    book: DynamicBookReference? = nil,
    likeCount: Int = 0,
    commentCount: Int = 0,
    favoriteCount: Int = 0,
    liked: Bool = false,
    favorited: Bool = false,
    time: Date? = Date(timeIntervalSince1970: 1_766_800_000),
    read: Bool = false,
    feedTimeText: String? = "2026-12-27 10:00:00"
) -> DynamicItem {
    DynamicItem(
        id: id,
        author: makeAuthor(),
        content: content ?? "动态 \(id)",
        media: media,
        topics: topics,
        bookReference: book,
        likeCount: likeCount,
        commentCount: commentCount,
        favoriteCount: favoriteCount,
        liked: liked,
        favorited: favorited,
        time: time,
        read: read,
        feedTimeText: feedTimeText
    )
}

func makeDynamicComment(
    _ id: Int,
    rootID: Int = 0,
    replyToID: Int? = nil,
    replyToNickname: String? = nil,
    author: CommentAuthor? = nil,
    content: String? = nil,
    likeCount: Int = 0,
    liked: Bool = false,
    replyCount: Int = 0,
    replies: [Comment] = [],
    isMine: Bool = false
) -> Comment {
    Comment(
        id: id,
        rootCommentID: rootID,
        replyToCommentID: replyToID,
        replyToNickname: replyToNickname,
        author: author ?? makeAuthor(uid: 7, nickname: "用户7"),
        content: content ?? "评论 \(id)",
        likeCount: likeCount,
        liked: liked,
        replyCount: replyCount,
        replies: replies,
        isMine: isMine
    )
}
