import XCTest
@testable import LKS

@MainActor
final class UserProfileDMTests: XCTestCase {
    func testOwnProfileHidesDMButton() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeDMHome(uid: 7, canFollow: false, isSelf: true, canDM: false))
        ]
        let viewModel = UserProfileViewModel(uid: 7)

        await viewModel.loadIfNeeded(api: api, cache: CommunityCache())
        XCTAssertFalse(viewModel.canShowDMButton)

        let other = UserProfileViewModel(uid: 8)
        other.applyViewerUID(8)
        XCTAssertFalse(other.canShowDMButton, "viewer 与主页 uid 相同也应隐藏私信按钮")
    }

    func testDMButtonVisibilityAndActionsForGuestAndAllowedUser() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeDMHome(uid: 7, canDM: true))
        ]
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: CommunityCache())

        XCTAssertTrue(viewModel.canShowDMButton)
        XCTAssertEqual(viewModel.dmAction(isGuest: true), .login)
        XCTAssertEqual(viewModel.dmAction(isGuest: false), .openConversation)

        viewModel.handleDMTap(isGuest: true)
        XCTAssertTrue(viewModel.showsLoginSheet)

        viewModel.dismissLogin(isAuthenticated: false)
        XCTAssertFalse(viewModel.showsLoginSheet)
        XCTAssertFalse(viewModel.hasPendingFollow, "私信登录引导不应触发关注待办")
    }

    func testDMButtonBlockedShowsSiteReasonAndGuestStillGatesLogin() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeDMHome(uid: 7, canDM: false, dmDisabledReason: "对方已关闭私信"))
        ]
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: CommunityCache())

        XCTAssertTrue(viewModel.canShowDMButton)
        XCTAssertEqual(viewModel.dmAction(isGuest: true), .login)
        XCTAssertEqual(viewModel.dmAction(isGuest: false), .blocked("对方已关闭私信"))
        XCTAssertEqual(viewModel.dmDisabledReason, "对方已关闭私信")

        viewModel.handleDMTap(isGuest: false)
        XCTAssertEqual(viewModel.feedbackMessage, "对方已关闭私信")
    }

    func testDMDisabledReasonFallsBackWhenServerOmitsText() async {
        let api = FakeAPIClient()
        api.publicUserHomeResponses = [
            .success(makeDMHome(uid: 7, canDM: false, dmDisabledReason: nil))
        ]
        let viewModel = UserProfileViewModel(uid: 7)
        await viewModel.loadIfNeeded(api: api, cache: CommunityCache())

        XCTAssertEqual(viewModel.dmAction(isGuest: false), .blocked("对方暂时无法接收私信"))
        XCTAssertEqual(viewModel.dmDisabledReason, "对方暂时无法接收私信")
    }

    private func makeDMHome(
        uid: Int,
        canFollow: Bool = true,
        isSelf: Bool = false,
        canDM: Bool,
        dmDisabledReason: String? = nil
    ) -> PublicUserPage {
        PublicUserPage(
            user: PublicUser(uid: uid, nickname: "用户\(uid)"),
            relation: PublicUserRelation(
                followed: false,
                isSelf: isSelf,
                canFollow: canFollow,
                canDM: canDM,
                dmDisabledReason: dmDisabledReason,
                blocked: false
            ),
            books: [],
            booksPage: 1,
            booksHasMore: false,
            booksTotal: 0,
            bookshelfSummary: nil
        )
    }
}
