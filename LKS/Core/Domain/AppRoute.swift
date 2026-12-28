import Foundation

enum AppRoute: Hashable, Sendable {
    case bookDetail(bookID: Int)
    case rankList
    case search
    case cacheManagement
    case about
    case userProfile(uid: Int)
    case followList(uid: Int, kind: FollowListKind)
    case dynamicFeed
    case dynamicDetail(dynamicID: Int)
    case dynamicDetailComment(dynamicID: Int, commentID: Int)
    case messageCenter
    case dmConversation(peerUID: Int, peerName: String)
    case bookDetailComment(bookID: Int, commentID: Int)
    case bookDetailRatingComment(bookID: Int, commentID: Int)
    case reader(target: ReaderTarget, volumeCommentsVolumeID: Int?, paragraphNo: Int?)
    case coverViewer(url: URL?, title: String, transitionID: String)
    case signInWelfare
    case readingStats
    case annotations(bookID: Int? = nil, bookTitle: String = "")
    case shareCard(content: ShareCardContent)
    case medalCenter
    case profileEdit
}
