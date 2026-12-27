import Foundation

enum AppRoute: Hashable, Sendable, Identifiable {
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
    case reader(target: ReaderTarget, volumeCommentsVolumeID: Int?, paragraphNo: Int?)

    var id: AppRoute { self }
}

struct UserProfileRoute: Identifiable, Hashable, Sendable {
    let uid: Int

    var id: Int { uid }
}
