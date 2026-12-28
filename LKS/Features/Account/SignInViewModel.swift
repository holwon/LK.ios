import Foundation
import Observation

@MainActor
@Observable
final class SignInViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var detail: SignInDetail?
    private(set) var isSubmitting = false
    private(set) var errorMessage: String?
    private(set) var successMessage: String?
    private(set) var loadErrorMessage: String?

    let uid: Int
    private let coordinator: DailySignInCoordinator
    private let now: () -> Date

    init(
        uid: Int,
        coordinator: DailySignInCoordinator,
        now: @escaping () -> Date = { .now }
    ) {
        self.uid = uid
        self.coordinator = coordinator
        self.now = now
    }

    var canSubmit: Bool {
        guard let detail, !isSubmitting else {
            return false
        }
        return detail.enabled && !detail.isSignedToday && detail.isClaimableToday
    }

    var buttonTitle: String {
        guard let detail else {
            return "立即签到"
        }
        if detail.isSignedToday {
            return "今日已签到"
        }
        if !detail.buttonText.isEmpty {
            return detail.buttonText
        }
        return "立即签到"
    }

    var statusText: String {
        guard let detail else {
            return ""
        }
        if detail.isSignedToday {
            return "今日已签到"
        }
        if detail.isClaimableToday {
            return "可签到"
        }
        if !detail.enabled {
            return "暂不可签到"
        }
        return "未到签到时间"
    }

    var progressTotal: Int {
        max(detail?.totalProgress ?? 0, detail?.rewards.count ?? 0)
    }

    var progressText: String {
        guard let detail else {
            return ""
        }
        let total = progressTotal
        guard total > 0 else {
            return "\(detail.progress)"
        }
        return "\(detail.progress) / \(total)"
    }

    func loadIfNeeded(api: any SignInAPI) async {
        guard !isLoaded else {
            return
        }
        await refresh(api: api)
    }

    func refresh(api: any SignInAPI) async {
        let hasDetail = detail != nil
        if !hasDetail {
            phase = .loading
        }
        loadErrorMessage = nil
        do {
            let latest = try await api.signInDetail()
            detail = latest
            phase = .loaded
            coordinator.applyStatus(latest)
        } catch {
            let message = errorMessage(for: error)
            if hasDetail {
                phase = .loaded
                loadErrorMessage = message
            } else {
                phase = .failed(message)
            }
        }
    }

    @discardableResult
    func claim(api: any SignInAPI) async -> DailySignInCoordinator.Outcome? {
        guard !isSubmitting else {
            return nil
        }
        isSubmitting = true
        errorMessage = nil
        successMessage = nil
        let outcome = await coordinator.claimNow(api: api, uid: uid)
        isSubmitting = false
        switch outcome {
        case .alreadySignedLocally, .alreadySigned:
            if let current = detail {
                detail = current.markingSignedToday()
            }
            successMessage = "今日已签到"
            await refresh(api: api)
        case .claimed(let rewardAmount, _):
            if let current = detail {
                detail = current.markingSignedToday(rewardAmount: rewardAmount > 0 ? rewardAmount : nil)
            }
            successMessage = rewardAmount > 0 ? "签到成功，获得 \(rewardAmount) 轻币" : "签到成功"
            await refresh(api: api)
        case .notClaimable:
            errorMessage = "当前不可签到"
            await refresh(api: api)
        case .failed:
            errorMessage = "签到失败，请稍后重试"
        }
        return outcome
    }

    private var isLoaded: Bool {
        if case .loaded = phase {
            return true
        }
        return false
    }

    private func errorMessage(for error: Error) -> String {
        guard let apiError = error as? APIError else {
            return "加载失败，请稍后重试"
        }
        return apiError.userMessage
    }
}
