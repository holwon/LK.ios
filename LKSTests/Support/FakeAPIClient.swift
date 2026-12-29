import Foundation
@testable import LKS

final class FakeAPIClient: APIClient, @unchecked Sendable {
    enum HomeFeedResponse {
        case success(BookPage)
        case failure(any Error)
    }

    typealias Response = HomeFeedResponse

    struct HomeFeedCall: Equatable {
        let channel: HomeChannel
        let page: Int
        let pageSize: Int
    }

    struct RankCall: Equatable {
        let scene: RankScene
        let page: Int
        let pageSize: Int
    }

    struct SearchCall: Equatable {
        let query: String
        let page: Int
        let pageSize: Int
        let channelCode: String?
        let primaryTag: String?
    }

    struct LoginCall: Equatable {
        let username: String
        let password: String
    }

    struct ShelfCall: Equatable {
        let bookID: Int
        let add: Bool
    }

    enum BookDetailResponse {
        case success(Book)
        case failure(any Error)
    }

    enum BookVolumesResponse {
        case success(VolumePage)
        case failure(any Error)
    }

    enum VolumeChaptersResponse {
        case success(ChapterPage)
        case failure(any Error)
    }

    enum ReaderBootstrapResponse {
        case success(ReaderBootstrap)
        case failure(any Error)
    }

    enum ChapterDetailResponse {
        case success(ChapterDetail)
        case failure(any Error)
    }

    enum ChapterParagraphsResponse {
        case success(ChapterDocument)
        case failure(any Error)
    }

    enum ToggleShelfResponse {
        case success
        case failure(any Error)
    }

    enum BookCommentsResponse {
        case success(CommentPage)
        case failure(any Error)
    }

    enum PublishCommentResponse {
        case success(PublishedComment)
        case failure(any Error)
    }

    enum LikeCommentResponse {
        case success(CommentLikeResult)
        case failure(any Error)
    }

    enum DeleteCommentResponse {
        case success
        case failure(any Error)
    }

    enum ReportReasonsResponse {
        case success(ReportReasons)
        case failure(any Error)
    }

    enum SubmitReportResponse {
        case success
        case failure(any Error)
    }

    enum ParagraphCommentsResponse {
        case success(ParagraphCommentPage)
        case failure(any Error)
    }

    enum PublishParagraphCommentResponse {
        case success(PublishedComment)
        case failure(any Error)
    }

    enum ToggleParagraphCommentVoteResponse {
        case success(CommentLikeResult)
        case failure(any Error)
    }

    enum DeleteParagraphCommentResponse {
        case success
        case failure(any Error)
    }

    struct LikeCommentCall: Equatable {
        let bookID: Int
        let scope: CommentScope
        let commentID: Int
        let like: Bool
    }

    struct DeleteCommentCall: Equatable {
        let bookID: Int
        let scope: CommentScope
        let commentID: Int
        let rootCommentID: Int
    }

    var homeFeedResponses: [HomeFeedResponse] = []
    private(set) var homeFeedCalls: [HomeFeedCall] = []

    var rankResponses: [HomeFeedResponse] = []
    private(set) var rankCalls: [RankCall] = []

    var searchResponses: [HomeFeedResponse] = []
    private(set) var searchCalls: [SearchCall] = []

    var taxonomy = SearchTaxonomy(channels: [], tags: [])
    var taxonomyError: (any Error)?

    var bookDetailResponses: [BookDetailResponse] = []
    var bookVolumesResponses: [BookVolumesResponse] = []
    var volumeChaptersResponses: [VolumeChaptersResponse] = []
    var volumeChaptersByVolume: [Int: [VolumeChaptersResponse]] = [:]
    private let volumeChaptersLock = NSLock()
    var readerBootstrapResponses: [ReaderBootstrapResponse] = []
    var chapterDetailResponses: [ChapterDetailResponse] = []
    var chapterParagraphsResponses: [ChapterParagraphsResponse] = []
    var chapterDetailByID: [Int: ChapterDetail] = [:]
    var chapterParagraphsByID: [Int: ChapterDocument] = [:]
    var chapterDetailErrors: [Int: any Error] = [:]
    var chapterParagraphsErrors: [Int: any Error] = [:]
    var chapterDetailDelayNanoseconds: UInt64 = 0
    private let chapterLoadTracker = ChapterLoadTracker()
    var peakConcurrentChapterLoads: Int {
        get async { await chapterLoadTracker.peak }
    }
    var toggleShelfResponses: [ToggleShelfResponse] = []

    private(set) var bookDetailCallCount = 0
    private(set) var bookVolumesCallCount = 0
    private(set) var volumeChaptersCallCount = 0
    private(set) var readerBootstrapCallCount = 0
    private(set) var chapterDetailCallCount = 0
    private(set) var chapterParagraphsCallCount = 0
    private(set) var volumeChapterRequests: [(volumeID: Int, page: Int)] = []
    private(set) var toggleShelfCalls: [ShelfCall] = []

    var loginSession: Session?
    var loginError: (any Error)?
    private(set) var loginCalls: [LoginCall] = []

    var restoreSessionValue: Session?
    var restoreSessionError: (any Error)?
    private(set) var restoreSessionKeys: [String] = []

    var logoutError: (any Error)?
    private(set) var logoutKeys: [String] = []

    var bookshelfPage: BookPage?
    var bookshelfError: (any Error)?
    private(set) var bookshelfCallCount = 0

    var historyPage: BookPage?
    var historyError: (any Error)?
    private(set) var historyCallCount = 0

    var toggleShelfError: (any Error)?
    var deleteHistoryError: (any Error)?
    private(set) var deletedHistoryBookIDs: [Int] = []

    var libraryStateValue = LibraryState(inShelf: false, lastChapterID: nil, lastProgressPercent: nil)
    var libraryStateError: (any Error)?

    var savedProgress: [ReadingProgress] = []
    var saveHistoryError: (any Error)?

    var readerSettingsValue: ReaderSettings?
    var readerSettingsError: (any Error)?
    var savedReaderSettings: [ReaderSettings] = []

    var bookCommentsResponses: [BookCommentsResponse] = []
    private(set) var bookCommentsCalls: [CommentQuery] = []
    var commentEmojis: [CommentEmoji] = []
    var commentEmojiError: (any Error)?
    private(set) var commentEmojiCallCount = 0
    var uploadImageResponses: [Result<UploadedMedia, any Error>] = []
    private(set) var uploadImageCalls: [ImageUploadRequest] = []
    var uploadImageDelayNanoseconds: UInt64 = 0

    var publishCommentResponses: [PublishCommentResponse] = []
    private(set) var publishCommentCalls: [CommentDraft] = []
    var likeCommentResponses: [LikeCommentResponse] = []
    private(set) var likeCommentCalls: [LikeCommentCall] = []
    var deleteCommentResponses: [DeleteCommentResponse] = []
    private(set) var deleteCommentCalls: [DeleteCommentCall] = []
    var reportReasonsResponses: [ReportReasonsResponse] = []
    private(set) var reportReasonsCallCount = 0
    var submitReportResponses: [SubmitReportResponse] = []
    private(set) var submitReportCalls: [ReportDraft] = []

    var paragraphCommentsResponses: [ParagraphCommentsResponse] = []
    private(set) var paragraphCommentsCalls: [ParagraphCommentQuery] = []
    var paragraphCommentRepliesResponses: [ParagraphCommentsResponse] = []
    private(set) var paragraphCommentRepliesCalls: [ParagraphCommentReplyQuery] = []
    var publishParagraphCommentResponses: [PublishParagraphCommentResponse] = []
    private(set) var publishParagraphCommentCalls: [ParagraphCommentDraft] = []
    var publishParagraphCommentReplyResponses: [PublishParagraphCommentResponse] = []
    private(set) var publishParagraphCommentReplyCalls: [ParagraphCommentReplyDraft] = []
    var toggleParagraphCommentVoteResponses: [ToggleParagraphCommentVoteResponse] = []
    private(set) var toggleParagraphCommentVoteCalls: [ParagraphCommentVote] = []
    var deleteParagraphCommentResponses: [DeleteParagraphCommentResponse] = []
    private(set) var deleteParagraphCommentCalls: [ParagraphCommentDeleteRequest] = []

    var homeFeedCallCount: Int { homeFeedCalls.count }

    func homeFeed(channel: HomeChannel, page: Int, pageSize: Int) async throws -> BookPage {
        homeFeedCalls.append(HomeFeedCall(channel: channel, page: page, pageSize: pageSize))
        return try consume(&homeFeedResponses)
    }

    func rankList(scene: RankScene, page: Int, pageSize: Int) async throws -> BookPage {
        rankCalls.append(RankCall(scene: scene, page: page, pageSize: pageSize))
        return try consume(&rankResponses)
    }

    func search(query: String, page: Int, pageSize: Int, channelCode: String?, primaryTag: String?) async throws -> BookPage {
        searchCalls.append(
            SearchCall(
                query: query,
                page: page,
                pageSize: pageSize,
                channelCode: channelCode,
                primaryTag: primaryTag
            )
        )
        return try consume(&searchResponses)
    }

    func searchTaxonomy() async throws -> SearchTaxonomy {
        if let taxonomyError {
            throw taxonomyError
        }
        return taxonomy
    }

    func bookDetail(bookID: Int) async throws -> Book {
        bookDetailCallCount += 1
        return try consume(&bookDetailResponses)
    }

    var bookVolumesDelayNanoseconds: UInt64 = 0
    var bookVolumesError: (any Error)?

    func bookVolumes(bookID: Int, page: Int, pageSize: Int) async throws -> VolumePage {
        bookVolumesCallCount += 1
        if bookVolumesDelayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: bookVolumesDelayNanoseconds)
        }
        if let bookVolumesError {
            throw bookVolumesError
        }
        return try consume(&bookVolumesResponses)
    }

    func volumeChapters(volumeID: Int, page: Int, pageSize: Int) async throws -> ChapterPage {
        let response: VolumeChaptersResponse? = volumeChaptersLock.withLock {
            volumeChaptersCallCount += 1
            volumeChapterRequests.append((volumeID: volumeID, page: page))
            if var responses = volumeChaptersByVolume[volumeID], !responses.isEmpty {
                let response = responses.removeFirst()
                volumeChaptersByVolume[volumeID] = responses
                return response
            }
            if !volumeChaptersResponses.isEmpty {
                return volumeChaptersResponses.removeFirst()
            }
            return nil
        }
        guard let response else {
            throw APIError.network("没有预设响应")
        }
        switch response {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    func chapterDetail(bookID: Int, chapterID: Int) async throws -> ChapterDetail {
        chapterDetailCallCount += 1
        await chapterLoadTracker.enter()
        defer { Task { await chapterLoadTracker.leave() } }
        if chapterDetailDelayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: chapterDetailDelayNanoseconds)
        }
        if let error = chapterDetailErrors[chapterID] {
            throw error
        }
        if let detail = chapterDetailByID[chapterID] {
            return detail
        }
        return try consume(&chapterDetailResponses)
    }

    func chapterParagraphs(bookID: Int, chapterID: Int) async throws -> ChapterDocument {
        chapterParagraphsCallCount += 1
        if let error = chapterParagraphsErrors[chapterID] {
            throw error
        }
        if let document = chapterParagraphsByID[chapterID] {
            return document
        }
        return try consume(&chapterParagraphsResponses)
    }

    func readerBootstrap(bookID: Int) async throws -> ReaderBootstrap {
        readerBootstrapCallCount += 1
        return try consume(&readerBootstrapResponses)
    }

    func bookLibraryState(bookID: Int) async throws -> LibraryState {
        if let libraryStateError {
            throw libraryStateError
        }
        return libraryStateValue
    }

    func login(username: String, password: String) async throws -> Session {
        loginCalls.append(LoginCall(username: username, password: password))
        if let loginError {
            throw loginError
        }
        guard let loginSession else {
            throw APIError.network("没有预设登录响应")
        }
        return loginSession
    }

    func restoreSession(securityKey: String) async throws -> Session? {
        restoreSessionKeys.append(securityKey)
        if let restoreSessionError {
            throw restoreSessionError
        }
        return restoreSessionValue
    }

    func logout(securityKey: String) async throws {
        logoutKeys.append(securityKey)
        if let logoutError {
            throw logoutError
        }
    }

    func bookshelf(page: Int, pageSize: Int) async throws -> BookPage {
        bookshelfCallCount += 1
        if let bookshelfError {
            throw bookshelfError
        }
        guard let bookshelfPage else {
            throw APIError.network("没有预设书架响应")
        }
        return bookshelfPage
    }

    func history(page: Int, pageSize: Int) async throws -> BookPage {
        historyCallCount += 1
        if let historyError {
            throw historyError
        }
        guard let historyPage else {
            throw APIError.network("没有预设历史响应")
        }
        return historyPage
    }

    func toggleShelf(bookID: Int, add: Bool) async throws {
        toggleShelfCalls.append(ShelfCall(bookID: bookID, add: add))
        if let toggleShelfError {
            throw toggleShelfError
        }
        guard !toggleShelfResponses.isEmpty else {
            return
        }
        switch toggleShelfResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
    }

    func saveHistory(_ progress: ReadingProgress) async throws {
        if let saveHistoryError {
            throw saveHistoryError
        }
        savedProgress.append(progress)
    }

    func deleteHistory(bookID: Int) async throws {
        deletedHistoryBookIDs.append(bookID)
        if let deleteHistoryError {
            throw deleteHistoryError
        }
    }

    func readerSettings() async throws -> ReaderSettings? {
        if let readerSettingsError {
            throw readerSettingsError
        }
        return readerSettingsValue
    }

    func saveReaderSettings(_ settings: ReaderSettings) async throws {
        savedReaderSettings.append(settings)
    }

    func bookComments(query: CommentQuery) async throws -> CommentPage {
        bookCommentsCalls.append(query)
        return try consume(&bookCommentsResponses)
    }

    func commentEmojiList() async throws -> [CommentEmoji] {
        commentEmojiCallCount += 1
        if let commentEmojiError {
            throw commentEmojiError
        }
        return commentEmojis
    }

    func uploadImage(_ request: ImageUploadRequest) async throws -> UploadedMedia {
        uploadImageCalls.append(request)
        if uploadImageDelayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: uploadImageDelayNanoseconds)
        }
        guard !uploadImageResponses.isEmpty else {
            throw APIError.network("没有预设上传响应")
        }
        return try uploadImageResponses.removeFirst().get()
    }

    func publishBookComment(_ draft: CommentDraft) async throws -> PublishedComment {
        publishCommentCalls.append(draft)
        guard !publishCommentResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch publishCommentResponses.removeFirst() {
        case .success(let published):
            return published
        case .failure(let error):
            throw error
        }
    }

    func likeBookComment(
        bookID: Int,
        scope: CommentScope,
        commentID: Int,
        like: Bool
    ) async throws -> CommentLikeResult {
        likeCommentCalls.append(
            LikeCommentCall(bookID: bookID, scope: scope, commentID: commentID, like: like)
        )
        guard !likeCommentResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch likeCommentResponses.removeFirst() {
        case .success(let result):
            return result
        case .failure(let error):
            throw error
        }
    }

    func deleteBookComment(
        bookID: Int,
        scope: CommentScope,
        commentID: Int,
        rootCommentID: Int
    ) async throws {
        deleteCommentCalls.append(
            DeleteCommentCall(
                bookID: bookID,
                scope: scope,
                commentID: commentID,
                rootCommentID: rootCommentID
            )
        )
        guard !deleteCommentResponses.isEmpty else {
            return
        }
        switch deleteCommentResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
    }

    enum PublicUserHomeResponse {
        case success(PublicUserPage)
        case failure(any Error)
    }

    enum PublicBookshelfResponse {
        case success(PublicBookshelfPage)
        case failure(any Error)
    }

    enum FollowPageResponse {
        case success(FollowPage)
        case failure(any Error)
    }

    enum UserFeedResponse {
        case success(DynamicPage)
        case failure(any Error)
    }

    enum DynamicFeedResponse {
        case success(DynamicPage)
        case failure(any Error)
    }

    enum DynamicDetailResponse {
        case success(DynamicItem)
        case failure(any Error)
    }

    enum DynamicUnreadResponse {
        case success(DynamicUnread)
        case failure(any Error)
    }

    enum MarkDynamicReadResponse {
        case success
        case failure(any Error)
    }

    enum DynamicCommentsResponse {
        case success(DynamicCommentPage)
        case failure(any Error)
    }

    enum PublishDynamicCommentResponse {
        case success(PublishedComment)
        case failure(any Error)
    }

    enum ToggleDynamicLikeResponse {
        case success(DynamicLikeResult)
        case failure(any Error)
    }

    enum ToggleDynamicFavoriteResponse {
        case success(DynamicFavoriteResult)
        case failure(any Error)
    }

    enum ToggleDynamicCommentVoteResponse {
        case success(CommentLikeResult)
        case failure(any Error)
    }

    enum DeleteDynamicCommentResponse {
        case success
        case failure(any Error)
    }

    enum DeleteDynamicResponse {
        case success
        case failure(any Error)
    }

    struct DynamicLikeCall: Equatable {
        let dynamicID: Int
        let like: Bool
    }

    struct DynamicFavoriteCall: Equatable {
        let dynamicID: Int
        let favorite: Bool
    }

    struct DynamicCommentVoteCall: Equatable {
        let dynamicID: Int
        let commentID: Int
        let like: Bool
    }

    struct DeleteDynamicCommentCall: Equatable {
        let dynamicID: Int
        let commentID: Int
    }

    struct DynamicFeedCall: Equatable {
        let tab: DynamicFeedTab
        let cursor: String?
        let page: Int
        let pageSize: Int
    }

    struct MarkDynamicReadCall: Equatable {
        let tab: DynamicFeedTab
        let lastReadDynamicID: Int
        let lastReadFeedTime: String
    }

    struct UserPageCall: Equatable {
        let uid: Int
        let page: Int
        let pageSize: Int
    }

    struct UserFeedCall: Equatable {
        let uid: Int
        let cursor: String?
        let page: Int
        let pageSize: Int
    }

    struct ToggleFollowCall: Equatable {
        let uid: Int
        let follow: Bool
    }

    struct MessageListCall: Equatable {
        let category: MessageCategory
        let page: Int
        let pageSize: Int
    }

    struct DMConversationCall: Equatable {
        let page: Int
        let pageSize: Int
    }

    struct DMMessageCall: Equatable {
        let peerUID: Int
        let page: Int
        let pageSize: Int
    }

    struct DMSendCall: Equatable {
        let peerUID: Int
        let content: String
    }

    var messageSummaryResponses: [Result<MessageSummary, any Error>] = []
    private(set) var messageSummaryCallCount = 0

    var messageListResponses: [Result<MessagePage, any Error>] = []
    private(set) var messageListCalls: [MessageListCall] = []

    var markMessagesReadResponses: [Result<Void, any Error>] = []
    private(set) var markMessagesReadCalls: [MessageReadScope] = []

    var dmConversationResponses: [Result<DMPage, any Error>] = []
    private(set) var dmConversationCalls: [DMConversationCall] = []

    var dmMessageResponses: [Result<DMMessagePage, any Error>] = []
    private(set) var dmMessageCalls: [DMMessageCall] = []

    var sendDMResponses: [Result<DMMessage?, any Error>] = []
    private(set) var sendDMCalls: [DMSendCall] = []

    var markDMReadResponses: [Result<Void, any Error>] = []
    private(set) var markDMReadCallCount = 0

    var dmThreadStateResponses: [Result<DMThreadState, any Error>] = []
    private(set) var dmThreadStateCalls: [Int] = []

    var publicUserHomeResponses: [PublicUserHomeResponse] = []
    private(set) var publicUserHomeCalls: [UserPageCall] = []

    var publicUserBookshelfResponses: [PublicBookshelfResponse] = []
    private(set) var publicUserBookshelfCalls: [UserPageCall] = []

    var userFollowingResponses: [FollowPageResponse] = []
    private(set) var userFollowingCalls: [UserPageCall] = []

    var userFollowersResponses: [FollowPageResponse] = []
    private(set) var userFollowersCalls: [UserPageCall] = []

    var toggleFollowResponses: [Result<UserFollowResult, any Error>] = []
    private(set) var toggleFollowCalls: [ToggleFollowCall] = []

    var myProfileResponses: [Result<PublicUser, any Error>] = []
    private(set) var myProfileCallCount = 0

    var userFeedResponses: [UserFeedResponse] = []
    private(set) var userFeedCalls: [UserFeedCall] = []

    var dynamicFeedResponses: [DynamicFeedResponse] = []
    private(set) var dynamicFeedCalls: [DynamicFeedCall] = []

    var dynamicDetailResponses: [DynamicDetailResponse] = []
    private(set) var dynamicDetailCalls: [Int] = []

    var dynamicUnreadResponses: [DynamicUnreadResponse] = []
    private(set) var dynamicUnreadCallCount = 0

    var markDynamicReadResponses: [MarkDynamicReadResponse] = []
    private(set) var markDynamicReadCalls: [MarkDynamicReadCall] = []

    var dynamicCommentsResponses: [DynamicCommentsResponse] = []
    private(set) var dynamicCommentsCalls: [DynamicCommentQuery] = []

    var publishDynamicCommentResponses: [PublishDynamicCommentResponse] = []
    private(set) var publishDynamicCommentCalls: [DynamicCommentDraft] = []

    var toggleDynamicLikeResponses: [ToggleDynamicLikeResponse] = []
    private(set) var toggleDynamicLikeCalls: [DynamicLikeCall] = []

    var toggleDynamicFavoriteResponses: [ToggleDynamicFavoriteResponse] = []
    private(set) var toggleDynamicFavoriteCalls: [DynamicFavoriteCall] = []

    var toggleDynamicCommentVoteResponses: [ToggleDynamicCommentVoteResponse] = []
    private(set) var toggleDynamicCommentVoteCalls: [DynamicCommentVoteCall] = []

    var deleteDynamicCommentResponses: [DeleteDynamicCommentResponse] = []
    private(set) var deleteDynamicCommentCalls: [DeleteDynamicCommentCall] = []

    var deleteDynamicResponses: [DeleteDynamicResponse] = []
    private(set) var deleteDynamicCallCount = 0
    private(set) var deleteDynamicCalls: [Int] = []

    struct TopicTagCall: Equatable {
        let query: String
        let limit: Int
    }

    var dynamicTopicTagsResponses: [Result<[TopicTag], any Error>] = []
    private(set) var dynamicTopicTagsCalls: [TopicTagCall] = []

    var publishShortPostResponses: [Result<PublishedDynamic, any Error>] = []
    private(set) var publishShortPostCalls: [DynamicPublishDraft] = []

    func publicUserHome(uid: Int, page: Int, pageSize: Int) async throws -> PublicUserPage {
        publicUserHomeCalls.append(UserPageCall(uid: uid, page: page, pageSize: pageSize))
        guard !publicUserHomeResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch publicUserHomeResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func publicUserBookshelf(uid: Int, page: Int, pageSize: Int) async throws -> PublicBookshelfPage {
        publicUserBookshelfCalls.append(UserPageCall(uid: uid, page: page, pageSize: pageSize))
        guard !publicUserBookshelfResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch publicUserBookshelfResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func userFollowing(uid: Int, page: Int, pageSize: Int) async throws -> FollowPage {
        userFollowingCalls.append(UserPageCall(uid: uid, page: page, pageSize: pageSize))
        guard !userFollowingResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch userFollowingResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func userFollowers(uid: Int, page: Int, pageSize: Int) async throws -> FollowPage {
        userFollowersCalls.append(UserPageCall(uid: uid, page: page, pageSize: pageSize))
        guard !userFollowersResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch userFollowersResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func toggleUserFollow(uid: Int, follow: Bool) async throws -> UserFollowResult {
        toggleFollowCalls.append(ToggleFollowCall(uid: uid, follow: follow))
        guard !toggleFollowResponses.isEmpty else {
            return UserFollowResult(followed: follow, followerCount: nil)
        }
        return try toggleFollowResponses.removeFirst().get()
    }

    func myProfile() async throws -> PublicUser {
        myProfileCallCount += 1
        guard !myProfileResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try myProfileResponses.removeFirst().get()
    }

    func userFeed(uid: Int, cursor: String?, page: Int, pageSize: Int) async throws -> DynamicPage {
        userFeedCalls.append(UserFeedCall(uid: uid, cursor: cursor, page: page, pageSize: pageSize))
        guard !userFeedResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch userFeedResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func dynamicFeed(tab: DynamicFeedTab, cursor: String?, page: Int, pageSize: Int) async throws -> DynamicPage {
        dynamicFeedCalls.append(
            DynamicFeedCall(tab: tab, cursor: cursor, page: page, pageSize: pageSize)
        )
        guard !dynamicFeedResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch dynamicFeedResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func dynamicDetail(dynamicID: Int) async throws -> DynamicItem {
        dynamicDetailCalls.append(dynamicID)
        guard !dynamicDetailResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch dynamicDetailResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func dynamicUnread() async throws -> DynamicUnread {
        dynamicUnreadCallCount += 1
        guard !dynamicUnreadResponses.isEmpty else {
            return .zero
        }
        switch dynamicUnreadResponses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    func markDynamicRead(
        tab: DynamicFeedTab,
        lastReadDynamicID: Int,
        lastReadFeedTime: String
    ) async throws {
        markDynamicReadCalls.append(
            MarkDynamicReadCall(
                tab: tab,
                lastReadDynamicID: lastReadDynamicID,
                lastReadFeedTime: lastReadFeedTime
            )
        )
        guard !markDynamicReadResponses.isEmpty else {
            return
        }
        switch markDynamicReadResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
    }

    func messageUnreadSummary() async throws -> MessageSummary {
        messageSummaryCallCount += 1
        guard !messageSummaryResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try messageSummaryResponses.removeFirst().get()
    }

    func messageList(category: MessageCategory, page: Int, pageSize: Int) async throws -> MessagePage {
        messageListCalls.append(MessageListCall(category: category, page: page, pageSize: pageSize))
        guard !messageListResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try messageListResponses.removeFirst().get()
    }

    func markMessagesRead(scope: MessageReadScope) async throws {
        markMessagesReadCalls.append(scope)
        guard !markMessagesReadResponses.isEmpty else {
            return
        }
        try markMessagesReadResponses.removeFirst().get()
    }

    func dmConversations(page: Int, pageSize: Int) async throws -> DMPage {
        dmConversationCalls.append(DMConversationCall(page: page, pageSize: pageSize))
        guard !dmConversationResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try dmConversationResponses.removeFirst().get()
    }

    func dmMessages(peerUID: Int, page: Int, pageSize: Int) async throws -> DMMessagePage {
        dmMessageCalls.append(DMMessageCall(peerUID: peerUID, page: page, pageSize: pageSize))
        guard !dmMessageResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try dmMessageResponses.removeFirst().get()
    }

    func sendDM(peerUID: Int, content: String) async throws -> DMMessage? {
        sendDMCalls.append(DMSendCall(peerUID: peerUID, content: content))
        guard !sendDMResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try sendDMResponses.removeFirst().get()
    }

    func markDMRead() async throws {
        markDMReadCallCount += 1
        guard !markDMReadResponses.isEmpty else {
            return
        }
        try markDMReadResponses.removeFirst().get()
    }

    func dmThreadState(peerUID: Int) async throws -> DMThreadState {
        dmThreadStateCalls.append(peerUID)
        guard !dmThreadStateResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try dmThreadStateResponses.removeFirst().get()
    }

    func dynamicComments(_ query: DynamicCommentQuery) async throws -> DynamicCommentPage {
        dynamicCommentsCalls.append(query)
        guard !dynamicCommentsResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch dynamicCommentsResponses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    func publishDynamicComment(_ draft: DynamicCommentDraft) async throws -> PublishedComment {
        publishDynamicCommentCalls.append(draft)
        guard !publishDynamicCommentResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch publishDynamicCommentResponses.removeFirst() {
        case .success(let published):
            return published
        case .failure(let error):
            throw error
        }
    }

    func toggleDynamicLike(dynamicID: Int, like: Bool) async throws -> DynamicLikeResult {
        toggleDynamicLikeCalls.append(DynamicLikeCall(dynamicID: dynamicID, like: like))
        guard !toggleDynamicLikeResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch toggleDynamicLikeResponses.removeFirst() {
        case .success(let result):
            return result
        case .failure(let error):
            throw error
        }
    }

    func toggleDynamicFavorite(dynamicID: Int, favorite: Bool) async throws -> DynamicFavoriteResult {
        toggleDynamicFavoriteCalls.append(DynamicFavoriteCall(dynamicID: dynamicID, favorite: favorite))
        guard !toggleDynamicFavoriteResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch toggleDynamicFavoriteResponses.removeFirst() {
        case .success(let result):
            return result
        case .failure(let error):
            throw error
        }
    }

    func toggleDynamicCommentVote(dynamicID: Int, commentID: Int, like: Bool) async throws -> CommentLikeResult {
        toggleDynamicCommentVoteCalls.append(
            DynamicCommentVoteCall(dynamicID: dynamicID, commentID: commentID, like: like)
        )
        guard !toggleDynamicCommentVoteResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch toggleDynamicCommentVoteResponses.removeFirst() {
        case .success(let result):
            return result
        case .failure(let error):
            throw error
        }
    }

    func deleteDynamicComment(dynamicID: Int, commentID: Int) async throws {
        deleteDynamicCommentCalls.append(
            DeleteDynamicCommentCall(dynamicID: dynamicID, commentID: commentID)
        )
        guard !deleteDynamicCommentResponses.isEmpty else {
            return
        }
        switch deleteDynamicCommentResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
    }

    func deleteDynamic(dynamicID: Int) async throws {
        deleteDynamicCallCount += 1
        deleteDynamicCalls.append(dynamicID)
        guard !deleteDynamicResponses.isEmpty else {
            return
        }
        switch deleteDynamicResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
    }

    func dynamicTopicTags(query: String, limit: Int) async throws -> [TopicTag] {
        dynamicTopicTagsCalls.append(TopicTagCall(query: query, limit: limit))
        guard !dynamicTopicTagsResponses.isEmpty else {
            return []
        }
        return try dynamicTopicTagsResponses.removeFirst().get()
    }

    func publishShortPost(_ draft: DynamicPublishDraft) async throws -> PublishedDynamic {
        publishShortPostCalls.append(draft)
        guard !publishShortPostResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return try publishShortPostResponses.removeFirst().get()
    }

    func reportReasons() async throws -> ReportReasons {
        reportReasonsCallCount += 1
        guard !reportReasonsResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch reportReasonsResponses.removeFirst() {
        case .success(let reasons):
            return reasons
        case .failure(let error):
            throw error
        }
    }

    func submitReport(_ draft: ReportDraft) async throws {
        submitReportCalls.append(draft)
        guard !submitReportResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch submitReportResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
    }

    func paragraphComments(_ query: ParagraphCommentQuery) async throws -> ParagraphCommentPage {
        paragraphCommentsCalls.append(query)
        guard !paragraphCommentsResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch paragraphCommentsResponses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    func paragraphCommentReplies(_ query: ParagraphCommentReplyQuery) async throws -> ParagraphCommentPage {
        paragraphCommentRepliesCalls.append(query)
        guard !paragraphCommentRepliesResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch paragraphCommentRepliesResponses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    func publishParagraphComment(_ draft: ParagraphCommentDraft) async throws -> PublishedComment {
        publishParagraphCommentCalls.append(draft)
        guard !publishParagraphCommentResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch publishParagraphCommentResponses.removeFirst() {
        case .success(let published):
            return published
        case .failure(let error):
            throw error
        }
    }

    func publishParagraphCommentReply(_ draft: ParagraphCommentReplyDraft) async throws -> PublishedComment {
        publishParagraphCommentReplyCalls.append(draft)
        guard !publishParagraphCommentReplyResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch publishParagraphCommentReplyResponses.removeFirst() {
        case .success(let published):
            return published
        case .failure(let error):
            throw error
        }
    }

    func toggleParagraphCommentVote(_ vote: ParagraphCommentVote) async throws -> CommentLikeResult {
        toggleParagraphCommentVoteCalls.append(vote)
        guard !toggleParagraphCommentVoteResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch toggleParagraphCommentVoteResponses.removeFirst() {
        case .success(let result):
            return result
        case .failure(let error):
            throw error
        }
    }

    func deleteParagraphComment(_ request: ParagraphCommentDeleteRequest) async throws {
        deleteParagraphCommentCalls.append(request)
        guard !deleteParagraphCommentResponses.isEmpty else {
            return
        }
        switch deleteParagraphCommentResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
    }

    var signInDetailValue = SignInDetail(
        enabled: true,
        title: "每日签到",
        subtitle: "",
        status: "unsigned",
        buttonText: "立即签到",
        buttonAction: "claim",
        claimable: true,
        claimed: false,
        progress: 1,
        totalProgress: 7,
        currentDay: 1,
        campaignKey: "new_user_7day_sign_v1",
        rewards: [],
        alternateSigned: false
    )
    var signInDetailError: (any Error)?
    private(set) var signInDetailCallCount = 0

    var claimSignInResult = SignInClaimResult(rewardAmount: 10, balance: 100, streakDays: 1)
    var claimSignInError: (any Error)?
    private(set) var claimSignInCallCount = 0

    var pollVoteResult: (item: DynamicItem?, poll: DynamicPoll?) = (nil, nil)
    var pollVoteError: (any Error)?
    struct PollVoteCall: Equatable {
        let dynamicID: Int
        let optionIDs: [String]
        let requestID: String
    }
    private(set) var pollVoteCalls: [PollVoteCall] = []

    var repostResult = RepostResult(dynamicID: 9001, quoteDynamicID: 8001, noop: false, item: nil)
    var repostError: (any Error)?
    private(set) var repostCalls: [RepostDraft] = []

    var medalCenterValue = MedalCenter()
    var medalCenterError: (any Error)?
    struct MedalCenterCall: Equatable {
        let page: Int
        let pageSize: Int
    }
    private(set) var medalCenterCalls: [MedalCenterCall] = []

    var myMedalsValue: [Medal] = []
    var myMedalsError: (any Error)?
    private(set) var myMedalsCallCount = 0

    var toggleMedalError: (any Error)?
    struct MedalToggleCall: Equatable {
        let medalID: String
        let act: MedalToggleAction
    }
    private(set) var medalToggleCalls: [MedalToggleCall] = []

    var claimMedalError: (any Error)?
    private(set) var claimMedalCalls: [String] = []

    var exchangeMedalError: (any Error)?
    private(set) var exchangeMedalCalls: [String] = []

    var profileUpdateResult = ProfileUpdateResult()
    var profileUpdateError: (any Error)?
    struct ProfileUpdateCall: Equatable {
        let nickname: String?
        let signature: String?
    }
    private(set) var profileUpdateCalls: [ProfileUpdateCall] = []

    var avatarUploadURL: URL? = URL(string: "https://img.example.test/avatar.jpg")
    var avatarUploadError: (any Error)?
    private(set) var avatarUploadRequests: [ImageUploadRequest] = []

    var serverBookmarks: [Bookmark] = []
    var serverBookmarksError: (any Error)?
    private(set) var serverBookmarkCalls: [Int] = []

    var addedBookmarkID = "bm-1"
    var addedBookmarkError: (any Error)?
    struct AddBookmarkCall: Equatable {
        let bookID: Int
        let chapterID: Int
        let position: Int
        let label: String
    }
    private(set) var addBookmarkCalls: [AddBookmarkCall] = []

    var deletedBookmarkError: (any Error)?
    private(set) var deletedBookmarkCalls: [String] = []

    var hotSearchItems: [HotSearchItem] = []
    var hotSearchError: (any Error)?
    private(set) var hotSearchCallCount = 0

    func signInDetail() async throws -> SignInDetail {
        signInDetailCallCount += 1
        if let signInDetailError {
            throw signInDetailError
        }
        return signInDetailValue
    }

    func claimSignIn() async throws -> SignInClaimResult {
        claimSignInCallCount += 1
        if let claimSignInError {
            throw claimSignInError
        }
        return claimSignInResult
    }

    func submitPollVote(
        dynamicID: Int,
        optionIDs: [String],
        requestID: String
    ) async throws -> (item: DynamicItem?, poll: DynamicPoll?) {
        pollVoteCalls.append(PollVoteCall(dynamicID: dynamicID, optionIDs: optionIDs, requestID: requestID))
        if let pollVoteError {
            throw pollVoteError
        }
        return pollVoteResult
    }

    func publishRepost(_ draft: RepostDraft) async throws -> RepostResult {
        repostCalls.append(draft)
        if let repostError {
            throw repostError
        }
        return repostResult
    }

    func myMedalCenter(page: Int, pageSize: Int) async throws -> MedalCenter {
        medalCenterCalls.append(MedalCenterCall(page: page, pageSize: pageSize))
        if let medalCenterError {
            throw medalCenterError
        }
        return medalCenterValue
    }

    func myMedals() async throws -> [Medal] {
        myMedalsCallCount += 1
        if let myMedalsError {
            throw myMedalsError
        }
        return myMedalsValue
    }

    func toggleMedal(medalID: String, act: MedalToggleAction) async throws {
        medalToggleCalls.append(MedalToggleCall(medalID: medalID, act: act))
        if let toggleMedalError {
            throw toggleMedalError
        }
    }

    func claimMedal(taskID: String) async throws {
        claimMedalCalls.append(taskID)
        if let claimMedalError {
            throw claimMedalError
        }
    }

    func exchangeMedal(goodsID: String) async throws {
        exchangeMedalCalls.append(goodsID)
        if let exchangeMedalError {
            throw exchangeMedalError
        }
    }

    func updateMyProfile(nickname: String?, signature: String?) async throws -> ProfileUpdateResult {
        profileUpdateCalls.append(ProfileUpdateCall(nickname: nickname, signature: signature))
        if let profileUpdateError {
            throw profileUpdateError
        }
        return profileUpdateResult
    }

    func uploadMyAvatar(_ request: ImageUploadRequest) async throws -> URL? {
        avatarUploadRequests.append(request)
        if let avatarUploadError {
            throw avatarUploadError
        }
        return avatarUploadURL
    }

    func bookmarks(bookID: Int) async throws -> [Bookmark] {
        serverBookmarkCalls.append(bookID)
        if let serverBookmarksError {
            throw serverBookmarksError
        }
        return serverBookmarks.map { bookmark in
            Bookmark(
                id: bookmark.id,
                bookID: bookID,
                chapterID: bookmark.chapterID,
                chapterTitle: bookmark.chapterTitle,
                volumeTitle: bookmark.volumeTitle,
                absoluteTextOffset: bookmark.absoluteTextOffset,
                progressPercent: bookmark.progressPercent,
                createdAt: bookmark.createdAt,
                serverID: bookmark.serverID,
                label: bookmark.label
            )
        }
    }

    func addBookmark(
        bookID: Int,
        chapterID: Int,
        position: Int,
        label: String
    ) async throws -> String {
        addBookmarkCalls.append(
            AddBookmarkCall(bookID: bookID, chapterID: chapterID, position: position, label: label)
        )
        if let addedBookmarkError {
            throw addedBookmarkError
        }
        return addedBookmarkID
    }

    func deleteBookmark(bookmarkID: String) async throws {
        deletedBookmarkCalls.append(bookmarkID)
        if let deletedBookmarkError {
            throw deletedBookmarkError
        }
    }

    func hotSearch() async throws -> [HotSearchItem] {
        hotSearchCallCount += 1
        if let hotSearchError {
            throw hotSearchError
        }
        return hotSearchItems
    }

    private func consume<T>(_ responses: inout [T]) throws -> T {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        return responses.removeFirst()
    }

    private func consume(_ responses: inout [HomeFeedResponse]) throws -> BookPage {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    private func consume(_ responses: inout [BookDetailResponse]) throws -> Book {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    private func consume(_ responses: inout [BookVolumesResponse]) throws -> VolumePage {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    private func consume(_ responses: inout [VolumeChaptersResponse]) throws -> ChapterPage {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    private func consume(_ responses: inout [ReaderBootstrapResponse]) throws -> ReaderBootstrap {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    private func consume(_ responses: inout [ChapterDetailResponse]) throws -> ChapterDetail {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    private func consume(_ responses: inout [ChapterParagraphsResponse]) throws -> ChapterDocument {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }

    private func consume(_ responses: inout [BookCommentsResponse]) throws -> CommentPage {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }
}

actor ChapterLoadTracker {
    private var active = 0
    private(set) var peak = 0

    func enter() {
        active += 1
        peak = max(peak, active)
    }

    func leave() {
        active = max(0, active - 1)
    }
}
