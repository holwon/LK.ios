import Foundation

enum SignInFixture: String, CaseIterable, Sendable {
    case claimed
    case claimable
    case locked
    case failed
    case loading
    case day4
    case day7
    case claimFailure = "claim-failure"
    case duplicate
    case submitting

    init?(arguments: [String]) {
        guard let index = arguments.firstIndex(of: "-signin-fixture"),
              index + 1 < arguments.count,
              let value = SignInFixture(rawValue: arguments[index + 1].lowercased())
        else {
            return nil
        }
        self = value
    }
}

#if DEBUG
actor SignInFixtureAPI: SignInAPI {
    private let fixture: SignInFixture
    private var detail: SignInDetail

    init(fixture: SignInFixture) {
        self.fixture = fixture
        detail = Self.makeDetail(fixture)
    }

    func signInDetail() async throws -> SignInDetail {
        switch fixture {
        case .failed:
            throw APIError.network("网络连接失败，请检查网络后重试")
        case .loading:
            try await Task.sleep(for: .seconds(30))
            return detail
        default:
            return detail
        }
    }

    func claimSignIn() async throws -> SignInClaimResult {
        switch fixture {
        case .claimFailure:
            throw APIError.network("网络连接失败，请检查网络后重试")
        case .submitting:
            try await Task.sleep(for: .seconds(3))
            return claimSuccess()
        case .duplicate:
            let signed = detail.markingSignedToday()
            detail = signed
            return SignInClaimResult(
                rewardAmount: 0,
                balance: 413,
                alreadyClaimed: true,
                detail: signed
            )
        default:
            return claimSuccess()
        }
    }

    private func claimSuccess() -> SignInClaimResult {
        let signed = detail.markingSignedToday(rewardAmount: 138)
        detail = signed
        return SignInClaimResult(
            rewardAmount: 138,
            balance: 551,
            streakDays: 1,
            alreadyClaimed: false,
            detail: signed
        )
    }

    private static func makeDetail(_ fixture: SignInFixture) -> SignInDetail {
        let currentDay: Int
        switch fixture {
        case .day7:
            currentDay = 7
        case .day4:
            currentDay = 4
        default:
            currentDay = 1
        }
        let claimed = fixture == .claimed || fixture == .day7 || fixture == .day4
        let claimable = fixture == .claimable || fixture == .claimFailure || fixture == .duplicate || fixture == .submitting
        let rewards: [SignInDay] = [
            (1, 138), (2, 154), (3, 105), (4, 100), (5, 120), (6, 150), (7, 220)
        ].map { day, amount in
            SignInDay(
                day: day,
                rewardAmount: amount,
                claimed: claimed && day <= currentDay,
                claimable: claimable && day == 1
            )
        }
        return SignInDetail(
            enabled: true,
            title: "7日签到",
            subtitle: "7日签到循环，连续签到领轻币",
            status: claimed ? "claimed" : (claimable ? "unsigned" : "disabled"),
            buttonText: claimed ? "今日已领" : (claimable ? "立即签到" : "未开启"),
            buttonAction: claimed ? "none" : (claimable ? "claim" : "none"),
            claimable: claimable,
            claimed: claimed,
            progress: claimed ? currentDay : (claimable ? 1 : 0),
            totalProgress: 7,
            currentDay: currentDay,
            campaignKey: "loop_7day_sign_v1",
            rewards: rewards,
            lastSuccessDate: Formatting.date(fromKey: "2026-12-28"),
            serverTime: Formatting.date(fromKey: "2026-12-28"),
            alternateSigned: false
        )
    }
}
#endif
