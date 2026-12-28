import Foundation
import XCTest
@testable import LKS

@MainActor
final class SignInViewModelTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("sign-in-viewmodel-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
        try super.tearDownWithError()
    }

    func testRefreshFailureWithoutDetailSetsFailedPhase() async {
        let stub = StubSignInAPI()
        stub.detailResponses = [.failure(APIError.network("离线"))]
        let model = makeModel(api: stub)

        await model.refresh(api: stub)

        XCTAssertEqual(model.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertNil(model.detail)
        XCTAssertNil(model.loadErrorMessage)
    }

    func testRefreshFailureWithExistingDetailKeepsContentAndShowsInlineError() async {
        let stub = StubSignInAPI()
        stub.detailResponses = [
            .success(Self.claimableDetail),
            .failure(APIError.timeout)
        ]
        let model = makeModel(api: stub)

        await model.refresh(api: stub)
        await model.refresh(api: stub)

        XCTAssertEqual(model.phase, .loaded)
        XCTAssertEqual(model.detail, Self.claimableDetail)
        XCTAssertEqual(model.loadErrorMessage, "请求超时，请稍后重试")
        XCTAssertNil(model.errorMessage)
        XCTAssertTrue(model.canSubmit)
    }

    func testClaimSuccessUpdatesDetailMessageAndProgress() async {
        let stub = StubSignInAPI()
        stub.detailResponses = [
            .success(Self.claimableDetail),
            .success(Self.claimableDetail),
            .success(Self.signedDetail)
        ]
        stub.claimResponses = [
            .success(SignInClaimResult(rewardAmount: 138, balance: 551, detail: Self.signedDetail))
        ]
        let model = makeModel(api: stub)
        await model.refresh(api: stub)

        let outcome = await model.claim(api: stub)

        XCTAssertEqual(outcome, .claimed(rewardAmount: 138, balance: 551))
        XCTAssertTrue(model.detail?.isSignedToday ?? false)
        XCTAssertEqual(model.detail?.todayReward?.rewardAmount, 138)
        XCTAssertEqual(model.successMessage, "签到成功，获得 138 轻币")
        XCTAssertNil(model.errorMessage)
        XCTAssertFalse(model.canSubmit)
        XCTAssertEqual(model.buttonTitle, "今日已签到")
        XCTAssertEqual(model.progressText, "1 / 7")
    }

    func testClaimFailureKeepsClaimableDetailAndError() async {
        let stub = StubSignInAPI()
        stub.detailResponses = [
            .success(Self.claimableDetail),
            .success(Self.claimableDetail)
        ]
        stub.claimResponses = [.failure(APIError.network("离线"))]
        let model = makeModel(api: stub)
        await model.refresh(api: stub)

        let outcome = await model.claim(api: stub)

        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(model.detail, Self.claimableDetail)
        XCTAssertEqual(model.errorMessage, "签到失败，请稍后重试")
        XCTAssertNil(model.successMessage)
        XCTAssertTrue(model.canSubmit)
        XCTAssertEqual(stub.detailCalls, 2)
    }

    func testDuplicateClaimResponseIsSignedWithSuccessMessage() async {
        let stub = StubSignInAPI()
        stub.detailResponses = [
            .success(Self.claimableDetail),
            .success(Self.claimableDetail),
            .success(Self.signedDetail)
        ]
        stub.claimResponses = [
            .success(SignInClaimResult(rewardAmount: 0, balance: 413, alreadyClaimed: true, detail: Self.signedDetail))
        ]
        let model = makeModel(api: stub)
        await model.refresh(api: stub)

        let outcome = await model.claim(api: stub)

        XCTAssertEqual(outcome, .alreadySigned)
        XCTAssertTrue(model.detail?.isSignedToday ?? false)
        XCTAssertEqual(model.successMessage, "今日已签到")
        XCTAssertNil(model.errorMessage)
        XCTAssertFalse(model.canSubmit)
    }

    func testProgressTextFallsBackToRewardCount() async {
        let detail = SignInDetail(
            enabled: true,
            title: "7日签到",
            progress: 1,
            totalProgress: 0,
            currentDay: 1,
            rewards: Self.rewards(claimedDays: [1])
        )
        let stub = StubSignInAPI()
        stub.detailResponses = [.success(detail)]
        let model = makeModel(api: stub)

        await model.refresh(api: stub)

        XCTAssertEqual(model.progressTotal, 7)
        XCTAssertEqual(model.progressText, "1 / 7")
    }

    func testStatusTextForLockedAndDisabledDetails() async {
        let locked = SignInDetail(
            enabled: true,
            title: "7日签到",
            status: "disabled",
            buttonText: "未开启",
            claimable: false,
            claimed: false,
            progress: 0,
            totalProgress: 7,
            currentDay: 1,
            rewards: Self.rewards(claimedDays: [])
        )
        let disabled = SignInDetail(
            enabled: false,
            title: "7日签到",
            status: "disabled",
            buttonText: "未开启",
            claimable: false,
            claimed: false,
            progress: 0,
            totalProgress: 7,
            currentDay: 1,
            rewards: Self.rewards(claimedDays: [])
        )
        let stub = StubSignInAPI()
        stub.detailResponses = [.success(locked), .success(disabled)]
        let model = makeModel(api: stub)

        await model.refresh(api: stub)
        XCTAssertEqual(model.statusText, "未到签到时间")
        XCTAssertEqual(model.buttonTitle, "未开启")
        XCTAssertFalse(model.canSubmit)

        await model.refresh(api: stub)
        XCTAssertEqual(model.statusText, "暂不可签到")
        XCTAssertFalse(model.canSubmit)
    }

    func testNextRewardAndCycleCompletion() {
        let day1 = SignInDetail(
            enabled: true,
            title: "7日签到",
            claimed: true,
            progress: 1,
            totalProgress: 7,
            currentDay: 1,
            rewards: Self.rewards(claimedDays: [1])
        )
        let day7 = SignInDetail(
            enabled: true,
            title: "7日签到",
            claimed: true,
            progress: 7,
            totalProgress: 7,
            currentDay: 7,
            rewards: Self.rewards(claimedDays: Set(1...7))
        )

        XCTAssertEqual(day1.nextReward?.day, 2)
        XCTAssertEqual(day1.nextReward?.rewardAmount, 154)
        XCTAssertFalse(day1.isCycleComplete)
        XCTAssertNil(day7.nextReward)
        XCTAssertTrue(day7.isCycleComplete)
    }

    private func makeModel(api: StubSignInAPI) -> SignInViewModel {
        let coordinator = DailySignInCoordinator(
            stateStore: SignInStateStore(directory: directory),
            now: { Formatting.date(fromKey: "2026-12-28") ?? .now }
        )
        return SignInViewModel(uid: 7, coordinator: coordinator)
    }

    private static let claimableDetail = SignInDetail(
        enabled: true,
        title: "7日签到",
        subtitle: "7日签到循环，连续签到领轻币",
        status: "unsigned",
        buttonText: "立即签到",
        buttonAction: "claim",
        claimable: true,
        claimed: false,
        progress: 1,
        totalProgress: 7,
        currentDay: 1,
        rewards: rewards(claimedDays: []),
        lastSuccessDate: Formatting.date(fromKey: "2026-12-28")
    )

    private static let signedDetail = SignInDetail(
        enabled: true,
        title: "7日签到",
        subtitle: "7日签到循环，连续签到领轻币",
        status: "claimed",
        buttonText: "今日已领",
        buttonAction: "none",
        claimable: false,
        claimed: true,
        progress: 1,
        totalProgress: 7,
        currentDay: 1,
        rewards: rewards(claimedDays: [1]),
        lastSuccessDate: Formatting.date(fromKey: "2026-12-28")
    )

    private static func rewards(claimedDays: Set<Int>) -> [SignInDay] {
        let amounts = [138, 154, 105, 100, 120, 150, 220]
        return amounts.enumerated().map { index, amount in
            let day = index + 1
            return SignInDay(
                day: day,
                rewardAmount: amount,
                claimed: claimedDays.contains(day),
                claimable: false
            )
        }
    }
}

private final class StubSignInAPI: SignInAPI, @unchecked Sendable {
    var detailResponses: [Result<SignInDetail, Error>] = []
    var claimResponses: [Result<SignInClaimResult, Error>] = []
    private(set) var detailCalls = 0
    private(set) var claimCalls = 0

    func signInDetail() async throws -> SignInDetail {
        detailCalls += 1
        guard !detailResponses.isEmpty else {
            throw APIError.network("unexpected detail call")
        }
        return try detailResponses.removeFirst().get()
    }

    func claimSignIn() async throws -> SignInClaimResult {
        claimCalls += 1
        guard !claimResponses.isEmpty else {
            throw APIError.network("unexpected claim call")
        }
        return try claimResponses.removeFirst().get()
    }
}
