import XCTest
@testable import LKS

@MainActor
final class ReportViewModelTests: XCTestCase {
    private let defaultReasons = ReportReasons(
        reasons: [
            ReportReason(code: "spam_ad", text: "垃圾广告"),
            ReportReason(code: "abuse_harass", text: "辱骂骚扰")
        ],
        supportsBlockUser: true,
        reasonTextRequired: true,
        reasonTextMinLength: 10,
        reasonTextMaxLength: 200,
        reasonTextPlaceholder: "请具体说明问题"
    )

    func testLoadReasonsSelectsFirstReasonAndAppliesRules() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        let viewModel = ReportViewModel(target: .bookComment(bookID: 1338, commentID: 11))

        XCTAssertEqual(viewModel.phase, .idle)

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.availableReasons, defaultReasons.reasons)
        XCTAssertEqual(viewModel.selectedReasonCode, "spam_ad")
        XCTAssertTrue(viewModel.supportsBlockUser)
        XCTAssertTrue(viewModel.reasonTextRequired)
        XCTAssertEqual(viewModel.reasonTextMinLength, 10)
        XCTAssertEqual(viewModel.reasonTextMaxLength, 200)
        XCTAssertEqual(viewModel.placeholder, "请具体说明问题")
        XCTAssertFalse(viewModel.canSubmit)
        XCTAssertEqual(api.reportReasonsCallCount, 1)
    }

    func testLoadFailureShowsErrorAndRetryLoadsReasons() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [
            .failure(APIError.network("断网")),
            .success(defaultReasons)
        ]
        let viewModel = ReportViewModel(target: .bookComment(bookID: 1338, commentID: 11))

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.availableReasons.isEmpty)
        XCTAssertFalse(viewModel.canSubmit)

        await viewModel.retry(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.availableReasons, defaultReasons.reasons)
        XCTAssertEqual(api.reportReasonsCallCount, 2)
    }

    func testRequiredExplanationBelowMinimumBlocksSubmitAndCountsEffectiveCharacters() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        let viewModel = ReportViewModel(target: .bookComment(bookID: 1338, commentID: 11))
        await viewModel.load(api: api)

        viewModel.updateReasonText("你好，世界！ 你好，世界！")

        XCTAssertEqual(viewModel.effectiveTextLength, 8)
        XCTAssertEqual(viewModel.validationMessage, "请至少填写 10 个字的问题说明")
        XCTAssertTrue(viewModel.showsValidationMessage)
        XCTAssertFalse(viewModel.canSubmit)

        await viewModel.submit(api: api)

        XCTAssertTrue(api.submitReportCalls.isEmpty)
        XCTAssertTrue(viewModel.didAttemptSubmit)
        XCTAssertFalse(viewModel.didSubmit)

        viewModel.updateReasonText("这是一段足够长的举报说明文字")

        XCTAssertEqual(viewModel.effectiveTextLength, 14)
        XCTAssertNil(viewModel.validationMessage)
        XCTAssertTrue(viewModel.canSubmit)
    }

    func testExplanationOverMaximumBlocksSubmit() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        let viewModel = ReportViewModel(target: .bookComment(bookID: 1338, commentID: 11))
        await viewModel.load(api: api)

        viewModel.updateReasonText(String(repeating: "字", count: 201))

        XCTAssertEqual(viewModel.validationMessage, "说明最多 200 字")
        XCTAssertFalse(viewModel.canSubmit)
        XCTAssertTrue(viewModel.showsValidationMessage)
    }

    func testOptionalExplanationAllowsEmptyText() async {
        let api = FakeAPIClient()
        let optionalReasons = ReportReasons(
            reasons: [ReportReason(code: "other", text: "其他")],
            supportsBlockUser: false,
            reasonTextRequired: false,
            reasonTextMinLength: 10,
            reasonTextMaxLength: 200,
            reasonTextPlaceholder: "补充说明"
        )
        api.reportReasonsResponses = [.success(optionalReasons)]
        api.submitReportResponses = [.success]
        let viewModel = ReportViewModel(target: .dynamic(dynamicID: 500))
        await viewModel.load(api: api)

        XCTAssertNil(viewModel.validationMessage)
        XCTAssertTrue(viewModel.canSubmit)

        await viewModel.submit(api: api)

        XCTAssertEqual(
            api.submitReportCalls,
            [ReportDraft(target: .dynamic(dynamicID: 500), reasonCode: "other", reasonText: "", blockUser: false)]
        )
        XCTAssertTrue(viewModel.didSubmit)
    }

    func testSubmitSendsDraftAndMarksSuccess() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        api.submitReportResponses = [.success]
        let target = ReportTarget.bookComment(
            bookID: 1338,
            volumeID: 0,
            commentID: 11,
            parentID: 0,
            contentSnapshot: "评论内容"
        )
        let viewModel = ReportViewModel(target: target)
        await viewModel.load(api: api)

        viewModel.selectReason("abuse_harass")
        viewModel.updateReasonText("  这是垃圾广告内容请处理  ")
        viewModel.setBlockUser(true)
        await viewModel.submit(api: api)

        XCTAssertEqual(
            api.submitReportCalls,
            [
                ReportDraft(
                    target: target,
                    reasonCode: "abuse_harass",
                    reasonText: "这是垃圾广告内容请处理",
                    blockUser: true
                )
            ]
        )
        XCTAssertTrue(viewModel.didSubmit)
        XCTAssertEqual(viewModel.successMessage, "举报已提交")
        XCTAssertFalse(viewModel.isSubmitting)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.canSubmit)
    }

    func testSubmitFailureKeepsInputAndAllowsRetry() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        api.submitReportResponses = [
            .failure(APIError.timeout),
            .success
        ]
        let target = ReportTarget.bookComment(bookID: 1338, commentID: 11)
        let viewModel = ReportViewModel(target: target)
        await viewModel.load(api: api)
        viewModel.selectReason("abuse_harass")
        viewModel.updateReasonText("这是垃圾广告内容请处理")
        viewModel.setBlockUser(true)

        await viewModel.submit(api: api)

        XCTAssertFalse(viewModel.didSubmit)
        XCTAssertFalse(viewModel.isSubmitting)
        XCTAssertEqual(viewModel.errorMessage, "请求超时，请稍后重试")
        XCTAssertEqual(viewModel.selectedReasonCode, "abuse_harass")
        XCTAssertEqual(viewModel.reasonText, "这是垃圾广告内容请处理")
        XCTAssertTrue(viewModel.blockUser)
        XCTAssertTrue(viewModel.canSubmit)

        await viewModel.submit(api: api)

        XCTAssertEqual(api.submitReportCalls.count, 2)
        XCTAssertTrue(viewModel.didSubmit)
        XCTAssertNil(viewModel.errorMessage)
    }

    func testBlockUserStaysDisabledWhenUnsupported() async {
        let api = FakeAPIClient()
        let unsupported = ReportReasons(
            reasons: [ReportReason(code: "spam_ad", text: "垃圾广告")],
            supportsBlockUser: false
        )
        api.reportReasonsResponses = [.success(unsupported)]
        api.submitReportResponses = [.success]
        let target = ReportTarget.bookComment(bookID: 1338, commentID: 11)
        let viewModel = ReportViewModel(target: target)
        await viewModel.load(api: api)

        viewModel.setBlockUser(true)
        viewModel.updateReasonText("这是垃圾广告内容请处理")
        await viewModel.submit(api: api)

        XCTAssertFalse(viewModel.blockUser)
        XCTAssertEqual(api.submitReportCalls.first?.blockUser, false)
    }

    func testSubmitUnauthorizedNotifiesCallbackAndKeepsInput() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        api.submitReportResponses = [.failure(APIError.unauthorized)]
        let viewModel = ReportViewModel(target: .bookComment(bookID: 1338, commentID: 11))
        await viewModel.load(api: api)
        viewModel.updateReasonText("这是垃圾广告内容请处理")
        var unauthorized = false

        await viewModel.submit(api: api, onUnauthorized: { unauthorized = true })

        XCTAssertTrue(unauthorized)
        XCTAssertFalse(viewModel.didSubmit)
        XCTAssertEqual(viewModel.errorMessage, "登录已失效，请重新登录")
        XCTAssertEqual(viewModel.reasonText, "这是垃圾广告内容请处理")
    }

    func testGuestReportTriggersLoginGateAndResumesAfterLogin() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = comment(id: 1, content: "根评论")
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let target = ReportTarget.bookComment(
            bookID: 1338,
            volumeID: 0,
            commentID: 1,
            parentID: 0,
            contentSnapshot: "根评论"
        )

        viewModel.openReport(comment: root, rootCommentID: 0, isGuest: true)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .report(target))
        XCTAssertTrue(viewModel.hasPendingAction)

        await viewModel.resumePendingAction(api: api, cache: cache, author: author())

        XCTAssertEqual(viewModel.sheetRoute, .report(target))
        XCTAssertFalse(viewModel.hasPendingAction)
    }

    func testReplyReportTargetUsesRootCommentAsParentID() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let reply = comment(id: 11, rootID: 1, content: "回复内容")
        let root = comment(id: 1, content: "根评论", replies: [reply], replyCount: 1)
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openReport(comment: root, rootCommentID: 0, isGuest: false)
        XCTAssertEqual(
            viewModel.sheetRoute,
            .report(
                ReportTarget.bookComment(
                    bookID: 1338,
                    volumeID: 0,
                    commentID: 1,
                    parentID: 0,
                    contentSnapshot: "根评论"
                )
            )
        )

        viewModel.openReport(comment: reply, rootCommentID: 1, isGuest: false)
        XCTAssertEqual(
            viewModel.sheetRoute,
            .report(
                ReportTarget.bookComment(
                    bookID: 1338,
                    volumeID: 0,
                    commentID: 11,
                    parentID: 1,
                    contentSnapshot: "回复内容"
                )
            )
        )
    }

    func testVolumeAndRatingScopesMapTargetTypes() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let root = comment(id: 1, content: "根评论")
        api.bookCommentsResponses = [
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1)),
            .success(CommentPage(items: [root], page: 1, hasMore: false, total: 1))
        ]

        let volumeViewModel = BookCommentsViewModel(bookID: 1338, scope: .volume(volumeID: 9))
        await volumeViewModel.loadIfNeeded(api: api, cache: cache)
        volumeViewModel.openReport(comment: root, rootCommentID: 0, isGuest: false)
        XCTAssertEqual(
            volumeViewModel.sheetRoute,
            .report(
                ReportTarget.bookComment(
                    bookID: 1338,
                    volumeID: 9,
                    commentID: 1,
                    parentID: 0,
                    contentSnapshot: "根评论"
                )
            )
        )

        let ratingViewModel = BookCommentsViewModel(bookID: 1338, scope: .rating)
        await ratingViewModel.loadIfNeeded(api: api, cache: cache)
        ratingViewModel.openReport(comment: root, rootCommentID: 0, isGuest: false)
        XCTAssertEqual(
            ratingViewModel.sheetRoute,
            .report(
                ReportTarget.ratingComment(
                    bookID: 1338,
                    commentID: 1,
                    parentID: 0,
                    contentSnapshot: "根评论"
                )
            )
        )
    }

    func testReportDraftSnapshotRestoresReasonTextReasonAndBlockUserAfterReload() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        let snapshot = ReportDraftSnapshot(
            selectedReasonCode: "abuse_harass",
            reasonText: "这是已经填写好的举报说明文字",
            blockUser: true
        )
        let viewModel = ReportViewModel(
            target: .bookComment(bookID: 1338, commentID: 11),
            snapshot: snapshot
        )

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.selectedReasonCode, "abuse_harass")
        XCTAssertEqual(viewModel.reasonText, "这是已经填写好的举报说明文字")
        XCTAssertTrue(viewModel.blockUser)
        XCTAssertTrue(viewModel.canSubmit)
        XCTAssertEqual(viewModel.snapshot, snapshot)
    }

    func testReportUnauthorizedKeepsLatestSnapshotForResume() async {
        let api = FakeAPIClient()
        api.reportReasonsResponses = [.success(defaultReasons)]
        api.submitReportResponses = [.failure(APIError.unauthorized)]
        let target = ReportTarget.bookComment(bookID: 1338, commentID: 11)
        let viewModel = ReportViewModel(target: target)
        await viewModel.load(api: api)
        viewModel.selectReason("abuse_harass")
        viewModel.updateReasonText("这是已经填写好的举报说明文字")
        viewModel.setBlockUser(true)
        var captured: ReportDraftSnapshot?

        await viewModel.submit(api: api, onUnauthorized: {
            captured = viewModel.snapshot
        })

        XCTAssertEqual(
            captured,
            ReportDraftSnapshot(
                selectedReasonCode: "abuse_harass",
                reasonText: "这是已经填写好的举报说明文字",
                blockUser: true
            )
        )
    }

    func testBookCommentsReportUnauthorizedKeepsDraftUntilSheetDismissed() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        let target = ReportTarget.bookComment(bookID: 1338, commentID: 11)
        let draft = ReportDraftSnapshot(
            selectedReasonCode: "spam_ad",
            reasonText: "这是已经填写好的举报说明文字",
            blockUser: true
        )

        viewModel.updateReportDraftSnapshot(draft)
        viewModel.handleReportUnauthorized(target: target, snapshot: draft)
        XCTAssertEqual(viewModel.reportDraftSnapshot, draft)

        await viewModel.resumePendingAction(api: api, cache: cache, author: author())
        XCTAssertEqual(viewModel.sheetRoute, .report(target))
        XCTAssertEqual(viewModel.reportDraftSnapshot, draft)

        viewModel.setSheetRoute(nil, isAuthenticated: true)
        XCTAssertNil(viewModel.reportDraftSnapshot)
    }

    func testReportUnauthorizedSwitchesToLoginAndResumesTarget() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        let target = ReportTarget.bookComment(bookID: 1338, commentID: 11)

        viewModel.handleReportUnauthorized(target: target)

        XCTAssertEqual(viewModel.sheetRoute, .login)
        XCTAssertEqual(viewModel.pendingAction, .report(target))

        await viewModel.resumePendingAction(api: api, cache: cache, author: author())

        XCTAssertEqual(viewModel.sheetRoute, .report(target))
        XCTAssertNil(viewModel.pendingAction)
    }

    private func author() -> CommentAuthor {
        CommentAuthor(
            uid: 42,
            nickname: "我",
            avatarURL: nil,
            levelName: nil,
            level: nil,
            medals: [],
            followed: false,
            canDM: false,
            dmDisabledReason: nil
        )
    }

    private func comment(
        id: Int,
        rootID: Int = 0,
        content: String = "",
        replies: [Comment] = [],
        replyCount: Int = 0
    ) -> Comment {
        Comment(
            id: id,
            rootCommentID: rootID,
            author: CommentAuthor(
                uid: id,
                nickname: "读者\(id)",
                avatarURL: nil,
                levelName: "平民",
                level: 1,
                medals: [],
                followed: false,
                canDM: false,
                dmDisabledReason: nil
            ),
            content: content,
            replyCount: replyCount,
            replies: replies
        )
    }
}
