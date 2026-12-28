import Foundation
import Observation

@MainActor
@Observable
final class DailySignInCoordinator {
    enum Outcome: Equatable {
        case alreadySignedLocally
        case alreadySigned
        case claimed(rewardAmount: Int, balance: Int?)
        case notClaimable
        case failed
    }

    private(set) var todayStatus: SignInStatusSnapshot?
    private(set) var lastError: String?
    private(set) var latestCoinBalance: Int?

    private let stateStore: SignInStateStore
    private let calendar: Calendar
    private let now: () -> Date
    private var lastAttemptedUID: Int?
    private var lastAttemptedDay: String?
    private var inFlight: Task<Outcome, Never>?

    init(
        stateStore: SignInStateStore,
        calendar: Calendar = .current,
        now: @escaping () -> Date = { .now }
    ) {
        self.stateStore = stateStore
        self.calendar = calendar
        self.now = now
    }

    var isRunning: Bool {
        inFlight != nil
    }

    @discardableResult
    func checkAndSignIn(api: any APIClient, uid: Int) async -> Outcome {
        let day = dayKey(for: now())
        guard lastAttemptedUID != uid || lastAttemptedDay != day else {
            return .alreadySignedLocally
        }
        if let inFlight {
            return await inFlight.value
        }
        let task = Task { () -> Outcome in
            defer { inFlight = nil }
            return await performCheckAndSignIn(api: api, uid: uid)
        }
        inFlight = task
        return await task.value
    }

    @discardableResult
    func claimNow(api: any APIClient, uid: Int) async -> Outcome {
        if let inFlight {
            return await inFlight.value
        }
        let task = Task { () -> Outcome in
            defer { inFlight = nil }
            return await performCheckAndSignIn(api: api, uid: uid)
        }
        inFlight = task
        return await task.value
    }

    func markChecked(uid: Int) {
        lastAttemptedUID = uid
        lastAttemptedDay = dayKey(for: now())
    }

    func applyStatus(_ detail: SignInDetail) {
        todayStatus = SignInStatusSnapshot(detail: detail)
    }

    func takeLatestCoinBalance() -> Int? {
        defer { latestCoinBalance = nil }
        return latestCoinBalance
    }

    func prepareForAccount(uid: Int) {
        guard lastAttemptedUID != uid else {
            return
        }
        lastAttemptedUID = nil
        lastAttemptedDay = nil
        todayStatus = nil
        lastError = nil
        latestCoinBalance = nil
        inFlight?.cancel()
        inFlight = nil
    }

    private func performCheckAndSignIn(api: any APIClient, uid: Int) async -> Outcome {
        let localDay = dayKey(for: now())
        do {
            var state = try? await stateStore.state(uid: uid)
            if state?.lastSignedDate == localDay {
                todayStatus = SignInStatusSnapshot(enabled: true, signed: true, claimable: false)
                if let balance = state?.lastBalance {
                    latestCoinBalance = balance
                }
                markChecked(uid: uid)
                return .alreadySignedLocally
            }

            let detail: SignInDetail
            do {
                detail = try await api.signInDetail()
            } catch APIError.unauthorized {
                return .failed
            } catch {
                lastError = userMessage(for: error)
                return .failed
            }
            todayStatus = SignInStatusSnapshot(detail: detail)

            let serverDay = detail.serverTime.map { dayKey(for: $0) }
            let effectiveDay = serverDay ?? localDay
            if detail.isSignedToday {
                var updated = state ?? SignInWelfareState()
                updated.lastSignedDate = effectiveDay
                updated.lastCheckedDate = effectiveDay
                updated.lastServerDate = detail.serverTime.map { Formatting.dateKey($0) }
                try? await stateStore.update(updated, uid: uid)
                markChecked(uid: uid)
                return .alreadySigned
            }

            guard detail.isClaimableToday else {
                var updated = state ?? SignInWelfareState()
                updated.lastCheckedDate = effectiveDay
                updated.lastServerDate = detail.serverTime.map { Formatting.dateKey($0) }
                try? await stateStore.update(updated, uid: uid)
                markChecked(uid: uid)
                return .notClaimable
            }

            let result: SignInClaimResult
            do {
                result = try await api.claimSignIn()
            } catch let APIError.business(_, message) where isDuplicateMessage(message) {
                let updated = SignInWelfareState(
                    lastSignedDate: effectiveDay,
                    lastCheckedDate: effectiveDay,
                    lastServerDate: detail.serverTime.map { Formatting.dateKey($0) },
                    lastRewardAmount: state?.lastRewardAmount,
                    lastBalance: state?.lastBalance
                )
                try? await stateStore.update(updated, uid: uid)
                todayStatus = SignInStatusSnapshot(detail: detail.markingSignedToday())
                markChecked(uid: uid)
                return .alreadySigned
            } catch APIError.unauthorized {
                return .failed
            } catch {
                lastError = userMessage(for: error)
                return .failed
            }

            let finalDetail = result.detail ?? detail.markingSignedToday(rewardAmount: result.rewardAmount)
            todayStatus = SignInStatusSnapshot(detail: finalDetail)
            if let balance = result.balance {
                latestCoinBalance = balance
            }

            var updated = state ?? SignInWelfareState()
            updated.lastSignedDate = effectiveDay
            updated.lastCheckedDate = effectiveDay
            updated.lastServerDate = detail.serverTime.map { Formatting.dateKey($0) }
            updated.lastRewardAmount = result.rewardAmount
            updated.lastBalance = result.balance ?? state?.lastBalance
            try? await stateStore.update(updated, uid: uid)
            markChecked(uid: uid)

            if result.alreadyClaimed {
                return .alreadySigned
            }
            return .claimed(rewardAmount: result.rewardAmount, balance: result.balance)
        } catch {
            lastError = userMessage(for: error)
            return .failed
        }
    }

    private func dayKey(for date: Date) -> String {
        Formatting.dateKey(date, calendar: calendar)
    }

    private func isDuplicateMessage(_ message: String) -> Bool {
        let normalized = message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.contains("已签到")
            || normalized.contains("重复领取")
            || normalized.contains("已领取")
            || normalized.contains("already")
    }

    private func userMessage(for error: Error) -> String {
        guard let apiError = error as? APIError else {
            return "签到失败，请稍后重试"
        }
        return apiError.userMessage
    }
}

struct SignInStatusSnapshot: Equatable, Sendable {
    let enabled: Bool
    let signed: Bool
    let claimable: Bool
    let title: String
    let subtitle: String
    let buttonText: String
    let progress: Int
    let totalProgress: Int
    let currentDay: Int
    let rewards: [SignInDay]

    init(enabled: Bool, signed: Bool, claimable: Bool) {
        self.enabled = enabled
        self.signed = signed
        self.claimable = claimable
        title = ""
        subtitle = ""
        buttonText = ""
        progress = 0
        totalProgress = 0
        currentDay = 0
        rewards = []
    }

    init(detail: SignInDetail) {
        enabled = detail.enabled
        signed = detail.isSignedToday
        claimable = detail.isClaimableToday
        title = detail.displayTitle
        subtitle = detail.subtitle
        buttonText = detail.buttonText
        progress = detail.progress
        totalProgress = detail.totalProgress
        currentDay = detail.currentDay
        rewards = detail.rewards
    }
}
