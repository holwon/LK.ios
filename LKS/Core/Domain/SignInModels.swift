import Foundation

struct SignInDay: Hashable, Sendable {
    let day: Int
    let rewardAmount: Int
    let claimed: Bool
    let claimable: Bool

    init(day: Int, rewardAmount: Int, claimed: Bool = false, claimable: Bool = false) {
        self.day = day
        self.rewardAmount = rewardAmount
        self.claimed = claimed
        self.claimable = claimable
    }
}

struct SignInDetail: Hashable, Sendable {
    let enabled: Bool
    let title: String
    let subtitle: String
    let status: String
    let buttonText: String
    let buttonAction: String
    let claimable: Bool
    let claimed: Bool
    let progress: Int
    let totalProgress: Int
    let currentDay: Int
    let campaignKey: String
    let rewards: [SignInDay]
    let lastSuccessDate: Date?
    let serverTime: Date?
    /// 站点或第三方写法中的额外「已签到」标记（signed / is_signed / signed_today / today_claimed / today_signed）。
    let alternateSigned: Bool

    init(
        enabled: Bool,
        title: String,
        subtitle: String = "",
        status: String = "",
        buttonText: String = "",
        buttonAction: String = "",
        claimable: Bool = false,
        claimed: Bool = false,
        progress: Int = 0,
        totalProgress: Int = 0,
        currentDay: Int = 0,
        campaignKey: String = "",
        rewards: [SignInDay] = [],
        lastSuccessDate: Date? = nil,
        serverTime: Date? = nil,
        alternateSigned: Bool = false
    ) {
        self.enabled = enabled
        self.title = title
        self.subtitle = subtitle
        self.status = status
        self.buttonText = buttonText
        self.buttonAction = buttonAction
        self.claimable = claimable
        self.claimed = claimed
        self.progress = progress
        self.totalProgress = totalProgress
        self.currentDay = currentDay
        self.campaignKey = campaignKey
        self.rewards = rewards
        self.lastSuccessDate = lastSuccessDate
        self.serverTime = serverTime
        self.alternateSigned = alternateSigned
    }

    var todayReward: SignInDay? {
        guard currentDay > 0 else {
            return nil
        }
        return rewards.first { $0.day == currentDay }
    }

    var nextReward: SignInDay? {
        rewards.first { $0.day == currentDay + 1 }
    }

    var isCycleComplete: Bool {
        totalProgress > 0 && progress >= totalProgress
    }

    var isSignedToday: Bool {
        if claimed || alternateSigned {
            return true
        }
        let normalizedStatus = status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ["signed", "claimed", "completed"].contains(normalizedStatus) {
            return true
        }
        let action = buttonAction.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ["signed", "claimed"].contains(action) {
            return true
        }
        return todayReward?.claimed ?? false
    }

    var isClaimableToday: Bool {
        guard enabled, !isSignedToday else {
            return false
        }
        if claimable {
            return true
        }
        let action = buttonAction.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return action == "claim" || action == "sign_in"
    }

    var displayTitle: String {
        title.isEmpty ? "每日签到" : title
    }

    func markingSignedToday(rewardAmount: Int? = nil) -> SignInDetail {
        SignInDetail(
            enabled: enabled,
            title: title,
            subtitle: subtitle,
            status: "claimed",
            buttonText: "今日已领",
            buttonAction: "none",
            claimable: false,
            claimed: true,
            progress: progress,
            totalProgress: totalProgress,
            currentDay: currentDay,
            campaignKey: campaignKey,
            rewards: rewards.map { day in
                guard day.day == currentDay else {
                    return day
                }
                return SignInDay(
                    day: day.day,
                    rewardAmount: rewardAmount ?? day.rewardAmount,
                    claimed: true,
                    claimable: false
                )
            },
            lastSuccessDate: lastSuccessDate,
            serverTime: serverTime,
            alternateSigned: true
        )
    }
}

struct SignInClaimResult: Hashable, Sendable {
    let rewardAmount: Int
    let balance: Int?
    let streakDays: Int?
    let alreadyClaimed: Bool
    let detail: SignInDetail?

    init(
        rewardAmount: Int = 0,
        balance: Int? = nil,
        streakDays: Int? = nil,
        alreadyClaimed: Bool = false,
        detail: SignInDetail? = nil
    ) {
        self.rewardAmount = rewardAmount
        self.balance = balance
        self.streakDays = streakDays
        self.alreadyClaimed = alreadyClaimed
        self.detail = detail
    }
}

struct SignInWelfareState: Codable, Hashable, Sendable {
    var lastSignedDate: String?
    var lastCheckedDate: String?
    var lastServerDate: String?
    var lastRewardAmount: Int?
    var lastBalance: Int?

    init(
        lastSignedDate: String? = nil,
        lastCheckedDate: String? = nil,
        lastServerDate: String? = nil,
        lastRewardAmount: Int? = nil,
        lastBalance: Int? = nil
    ) {
        self.lastSignedDate = lastSignedDate
        self.lastCheckedDate = lastCheckedDate
        self.lastServerDate = lastServerDate
        self.lastRewardAmount = lastRewardAmount
        self.lastBalance = lastBalance
    }
}
