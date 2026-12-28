import Foundation
import XCTest
@testable import LKS

@MainActor
final class SignInWelfareTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("sign-in-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
        try super.tearDownWithError()
    }

    func testSkipsNetworkWhenLocalStateAlreadySignedToday() async throws {
        let store = SignInStateStore(directory: directory)
        try await store.update(
            SignInWelfareState(lastSignedDate: "2026-12-28", lastCheckedDate: "2026-12-28"),
            uid: 7
        )
        let api = FakeAPIClient()
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)
        let detailCalls = await api.signInDetailCallCount
        let claimCalls = await api.claimSignInCallCount

        XCTAssertEqual(outcome, .alreadySignedLocally)
        XCTAssertEqual(detailCalls, 0)
        XCTAssertEqual(claimCalls, 0)
    }

    func testSignedStatusDoesNotClaimAndPersistsSignedDay() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = signedDetail(day: "2026-12-28")
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)
        let claimCalls = await api.claimSignInCallCount
        let state = try await store.state(uid: 7)

        XCTAssertEqual(outcome, .alreadySigned)
        XCTAssertEqual(claimCalls, 0)
        XCTAssertEqual(state.lastSignedDate, "2026-12-28")
    }

    func testClaimableClaimsOnceAndRecordsReward() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-28"))
        api.claimSignInResult = SignInClaimResult(rewardAmount: 20, balance: 120, streakDays: 2)
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)
        let claimCalls = await api.claimSignInCallCount
        let state = try await store.state(uid: 7)

        XCTAssertEqual(outcome, .claimed(rewardAmount: 20, balance: 120))
        XCTAssertEqual(claimCalls, 1)
        XCTAssertEqual(state.lastSignedDate, "2026-12-28")
        XCTAssertEqual(state.lastRewardAmount, 20)
        XCTAssertEqual(state.lastBalance, 120)
    }

    func testDuplicateClaimResponseIsTreatedAsSigned() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-28"))
        api.claimSignInError = APIError.business(code: 9001, message: "今日已签到")
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)
        let state = try await store.state(uid: 7)

        XCTAssertEqual(outcome, .alreadySigned)
        XCTAssertEqual(state.lastSignedDate, "2026-12-28")
    }

    func testNetworkFailureDoesNotRecordSignedDaySoNextLaunchRetries() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailError = APIError.network("离线")
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)
        let state = try await store.state(uid: 7)

        XCTAssertEqual(outcome, .failed)
        XCTAssertNil(state.lastSignedDate)
    }

    func testSameAccountSameDayOnlyChecksOnce() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-28"))
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        _ = await coordinator.checkAndSignIn(api: api, uid: 7)
        let second = await coordinator.checkAndSignIn(api: api, uid: 7)
        let detailCalls = await api.signInDetailCallCount
        let claimCalls = await api.claimSignInCallCount

        XCTAssertEqual(second, .alreadySignedLocally)
        XCTAssertEqual(detailCalls, 1)
        XCTAssertEqual(claimCalls, 1)
    }

    func testNewDayTriggersCheckAgain() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = signedDetail(day: "2026-12-28")
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })
        _ = await coordinator.checkAndSignIn(api: api, uid: 7)

        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-29"))
        let second = await coordinator.checkAndSignIn(api: api, uid: 7)
        XCTAssertEqual(second, .alreadySignedLocally, "同一天内不应重复触发")

        let nextDayCoordinator = DailySignInCoordinator(
            stateStore: store,
            now: { self.fixedDate("2026-12-29") }
        )
        api.signInDetailValue = signedDetail(day: "2026-12-29")
        let newDayOutcome = await nextDayCoordinator.checkAndSignIn(api: api, uid: 7)
        let detailCalls = await api.signInDetailCallCount

        XCTAssertEqual(newDayOutcome, .alreadySigned)
        XCTAssertGreaterThanOrEqual(detailCalls, 2)
    }

    func testAccountsAreIsolatedByUID() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-28"))
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        _ = await coordinator.checkAndSignIn(api: api, uid: 7)
        coordinator.prepareForAccount(uid: 8)
        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-28"))
        let second = await coordinator.checkAndSignIn(api: api, uid: 8)
        let first = try await store.state(uid: 7)
        let secondState = try await store.state(uid: 8)
        let claimCalls = await api.claimSignInCallCount

        XCTAssertEqual(second, .claimed(rewardAmount: 10, balance: 100))
        XCTAssertEqual(first.lastRewardAmount, 10)
        XCTAssertEqual(secondState.lastRewardAmount, 10)
        XCTAssertEqual(claimCalls, 2)
    }

    func testNotClaimableSkipsClaim() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = SignInDetail(
            enabled: false,
            title: "每日签到",
            status: "disabled",
            buttonText: "未开启"
        )
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)
        let claimCalls = await api.claimSignInCallCount

        XCTAssertEqual(outcome, .notClaimable)
        XCTAssertEqual(claimCalls, 0)
    }

    func testLocalSignedTodayPublishesSignedStatusWithoutNetwork() async throws {
        let store = SignInStateStore(directory: directory)
        try await store.update(
            SignInWelfareState(lastSignedDate: "2026-12-28", lastCheckedDate: "2026-12-28", lastBalance: 413),
            uid: 7
        )
        let api = FakeAPIClient()
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)

        XCTAssertEqual(outcome, .alreadySignedLocally)
        XCTAssertEqual(coordinator.todayStatus?.signed, true)
        XCTAssertEqual(coordinator.latestCoinBalance, 413)
        let detailCalls = await api.signInDetailCallCount
        XCTAssertEqual(detailCalls, 0)
    }

    func testClaimUpdatesTodayStatusRewardAndBalanceFromSiteWallet() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-28"))
        api.claimSignInResult = SignInClaimResult(
            rewardAmount: 138,
            balance: 551,
            alreadyClaimed: false,
            detail: signedDetail(day: "2026-12-28")
        )
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)

        XCTAssertEqual(outcome, .claimed(rewardAmount: 138, balance: 551))
        XCTAssertEqual(coordinator.todayStatus?.signed, true)
        XCTAssertEqual(coordinator.latestCoinBalance, 551)
        let state = try await store.state(uid: 7)
        XCTAssertEqual(state.lastRewardAmount, 138)
        XCTAssertEqual(state.lastBalance, 551)
        XCTAssertEqual(state.lastSignedDate, "2026-12-28")
    }

    func testAlreadyClaimedResponseIsTreatedAsSigned() async throws {
        let store = SignInStateStore(directory: directory)
        let api = FakeAPIClient()
        api.signInDetailValue = claimableDetail(serverTime: fixedDate("2026-12-28"))
        api.claimSignInResult = SignInClaimResult(
            rewardAmount: 138,
            balance: 413,
            alreadyClaimed: true,
            detail: signedDetail(day: "2026-12-28")
        )
        let coordinator = DailySignInCoordinator(stateStore: store, now: { self.fixedDate("2026-12-28") })

        let outcome = await coordinator.checkAndSignIn(api: api, uid: 7)

        XCTAssertEqual(outcome, .alreadySigned)
        XCTAssertEqual(coordinator.todayStatus?.signed, true)
        XCTAssertEqual(coordinator.latestCoinBalance, 413)
        let state = try await store.state(uid: 7)
        XCTAssertEqual(state.lastSignedDate, "2026-12-28")
        XCTAssertEqual(state.lastBalance, 413)
    }

    private func claimableDetail(serverTime: Date) -> SignInDetail {
        SignInDetail(
            enabled: true,
            title: "新手签到",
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
            rewards: [
                SignInDay(day: 1, rewardAmount: 10, claimed: false, claimable: true)
            ],
            serverTime: serverTime,
            alternateSigned: false
        )
    }

    private func signedDetail(day: String) -> SignInDetail {
        SignInDetail(
            enabled: true,
            title: "新手签到",
            status: "signed",
            claimable: false,
            claimed: true,
            progress: 1,
            totalProgress: 7,
            currentDay: 1,
            rewards: [
                SignInDay(day: 1, rewardAmount: 10, claimed: true, claimable: false)
            ],
            serverTime: Formatting.date(fromKey: day) ?? .now,
            alternateSigned: false
        )
    }

    private func fixedDate(_ day: String) -> Date {
        Formatting.date(fromKey: day) ?? .now
    }
}
