import Foundation

protocol APIClient: Sendable {
    func homeFeed(channel: HomeChannel, page: Int, pageSize: Int) async throws -> BookPage
    func rankList(scene: RankScene, page: Int, pageSize: Int) async throws -> BookPage
    func search(query: String, page: Int, pageSize: Int, channelCode: String?, primaryTag: String?) async throws -> BookPage
    func searchTaxonomy() async throws -> SearchTaxonomy
    func bookDetail(bookID: Int) async throws -> Book
    func bookVolumes(bookID: Int, page: Int, pageSize: Int) async throws -> VolumePage
    func volumeChapters(volumeID: Int, page: Int, pageSize: Int) async throws -> ChapterPage
    func chapterDetail(bookID: Int, chapterID: Int) async throws -> ChapterDetail
    func chapterParagraphs(bookID: Int, chapterID: Int) async throws -> ChapterDocument
    func readerBootstrap(bookID: Int) async throws -> ReaderBootstrap
    func bookLibraryState(bookID: Int) async throws -> LibraryState
    func login(username: String, password: String) async throws -> Session
    func restoreSession(securityKey: String) async throws -> Session?
    func logout(securityKey: String) async throws
    func bookshelf(page: Int, pageSize: Int) async throws -> BookPage
    func history(page: Int, pageSize: Int) async throws -> BookPage
    func toggleShelf(bookID: Int, add: Bool) async throws
    func saveHistory(_ progress: ReadingProgress) async throws
    func deleteHistory(bookID: Int) async throws
    func readerSettings() async throws -> ReaderSettings?
    func saveReaderSettings(_ settings: ReaderSettings) async throws
    func bookComments(query: CommentQuery) async throws -> CommentPage
    func commentEmojiList() async throws -> [CommentEmoji]
    func uploadImage(_ request: ImageUploadRequest) async throws -> UploadedMedia
    func publishBookComment(_ draft: CommentDraft) async throws -> PublishedComment
    func likeBookComment(bookID: Int, scope: CommentScope, commentID: Int, like: Bool) async throws -> CommentLikeResult
    func deleteBookComment(bookID: Int, scope: CommentScope, commentID: Int, rootCommentID: Int) async throws
    func publicUserHome(uid: Int, page: Int, pageSize: Int) async throws -> PublicUserPage
    func publicUserBookshelf(uid: Int, page: Int, pageSize: Int) async throws -> PublicBookshelfPage
    func userFollowing(uid: Int, page: Int, pageSize: Int) async throws -> FollowPage
    func userFollowers(uid: Int, page: Int, pageSize: Int) async throws -> FollowPage
    func toggleUserFollow(uid: Int, follow: Bool) async throws -> UserFollowResult
    func myProfile() async throws -> PublicUser
    func userFeed(uid: Int, cursor: String?, page: Int, pageSize: Int) async throws -> DynamicPage
    func dynamicFeed(tab: DynamicFeedTab, cursor: String?, page: Int, pageSize: Int) async throws -> DynamicPage
    func dynamicDetail(dynamicID: Int) async throws -> DynamicItem
    func dynamicComments(_ query: DynamicCommentQuery) async throws -> DynamicCommentPage
    func publishDynamicComment(_ draft: DynamicCommentDraft) async throws -> PublishedComment
    func toggleDynamicLike(dynamicID: Int, like: Bool) async throws -> DynamicLikeResult
    func toggleDynamicFavorite(dynamicID: Int, favorite: Bool) async throws -> DynamicFavoriteResult
    func toggleDynamicCommentVote(dynamicID: Int, commentID: Int, like: Bool) async throws -> CommentLikeResult
    func deleteDynamicComment(dynamicID: Int, commentID: Int) async throws
    func deleteDynamic(dynamicID: Int) async throws
    func dynamicTopicTags(query: String, limit: Int) async throws -> [TopicTag]
    func publishShortPost(_ draft: DynamicPublishDraft) async throws -> PublishedDynamic
    func dynamicUnread() async throws -> DynamicUnread
    func markDynamicRead(tab: DynamicFeedTab, lastReadDynamicID: Int, lastReadFeedTime: String) async throws
    func reportReasons() async throws -> ReportReasons
    func submitReport(_ draft: ReportDraft) async throws
    func paragraphComments(_ query: ParagraphCommentQuery) async throws -> ParagraphCommentPage
    func paragraphCommentReplies(_ query: ParagraphCommentReplyQuery) async throws -> ParagraphCommentPage
    func publishParagraphComment(_ draft: ParagraphCommentDraft) async throws -> PublishedComment
    func publishParagraphCommentReply(_ draft: ParagraphCommentReplyDraft) async throws -> PublishedComment
    func toggleParagraphCommentVote(_ vote: ParagraphCommentVote) async throws -> CommentLikeResult
    func deleteParagraphComment(_ request: ParagraphCommentDeleteRequest) async throws
    func messageUnreadSummary() async throws -> MessageSummary
    func messageList(category: MessageCategory, page: Int, pageSize: Int) async throws -> MessagePage
    func markMessagesRead(scope: MessageReadScope) async throws
    func dmConversations(page: Int, pageSize: Int) async throws -> DMPage
    func dmMessages(peerUID: Int, page: Int, pageSize: Int) async throws -> DMMessagePage
    func sendDM(peerUID: Int, content: String) async throws -> DMMessage?
    func markDMRead() async throws
    func dmThreadState(peerUID: Int) async throws -> DMThreadState
    func signInDetail() async throws -> SignInDetail
    func claimSignIn() async throws -> SignInClaimResult
    func submitPollVote(dynamicID: Int, optionIDs: [String], requestID: String) async throws -> (item: DynamicItem?, poll: DynamicPoll?)
    func publishRepost(_ draft: RepostDraft) async throws -> RepostResult
    func myMedalCenter(page: Int, pageSize: Int) async throws -> MedalCenter
    func myMedals() async throws -> [Medal]
    func toggleMedal(medalID: String, act: MedalToggleAction) async throws
    func claimMedal(taskID: String) async throws
    func exchangeMedal(goodsID: String) async throws
    func updateMyProfile(nickname: String?, signature: String?) async throws -> ProfileUpdateResult
    func uploadMyAvatar(_ request: ImageUploadRequest) async throws -> URL?
    func bookmarks(bookID: Int) async throws -> [Bookmark]
    func addBookmark(bookID: Int, chapterID: Int, position: Int, label: String) async throws -> String
    func deleteBookmark(bookmarkID: String) async throws
    func hotSearch() async throws -> [HotSearchItem]
}

enum MedalToggleAction: String, Sendable {
    case equip
    case unequip
}

protocol SessionProviding: Sendable {
    func securityKey() async -> String?
}

struct StaticSessionProvider: SessionProviding {
    let key: String?

    init(key: String?) {
        self.key = key
    }

    func securityKey() async -> String? {
        key
    }
}

enum HomeChannel: String, CaseIterable, Sendable {
    case hot
    case recentUpdates
    case original
    case fanfic
    case epub
    case lightnovel

    var displayName: String {
        switch self {
        case .hot: "热门"
        case .recentUpdates: "最近更新"
        case .original: "原创"
        case .fanfic: "同人"
        case .epub: "EPUB"
        case .lightnovel: "轻小说"
        }
    }

    var pageBase: Int {
        switch self {
        case .recentUpdates, .lightnovel: 0
        case .hot, .original, .fanfic, .epub: 1
        }
    }

    var path: String {
        switch self {
        case .hot: "/api/bff/home-feed-v1"
        case .recentUpdates: "/api/bff/home-recent-updates-feed-v1"
        case .original: "/api/bff/home-original-feed-v1"
        case .fanfic: "/api/bff/home-fanfic-feed-v1"
        case .epub: "/api/bff/home-epub-feed-v1"
        case .lightnovel: "/api/bff/home-lightnovel-feed-v1"
        }
    }
}

enum RankScene: String, CaseIterable, Sendable {
    case weeklyHot = "weekly_hot"
    case dailyFresh = "daily_fresh"

    var displayName: String {
        switch self {
        case .weeklyHot: "周榜"
        case .dailyFresh: "日榜"
        }
    }
}
