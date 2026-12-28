import Foundation

struct SignInRewardDTO: Decodable, Sendable {
    let day: FlexibleInt?
    let rewardAmount: FlexibleInt?
    let reward_amount: FlexibleInt?
    let claimed: FlexibleBool?
    let claimable: FlexibleBool?

    var resolvedDay: Int {
        day?.value ?? 0
    }

    var resolvedRewardAmount: Int {
        rewardAmount?.value ?? reward_amount?.value ?? 0
    }
}

struct SignInDetailDTO: Decodable, Sendable {
    let enabled: FlexibleBool?
    let type: FlexibleString?
    let title: FlexibleString?
    let subTitle: FlexibleString?
    let sub_title: FlexibleString?
    let status: FlexibleString?
    let signStatus: FlexibleString?
    let signedStatus: FlexibleString?
    let todayStatus: FlexibleString?
    let buttonText: FlexibleString?
    let button_text: FlexibleString?
    let buttonAction: FlexibleString?
    let button_action: FlexibleString?
    let claimable: FlexibleBool?
    let claimed: FlexibleBool?
    let progress: FlexibleInt?
    let totalProgress: FlexibleInt?
    let total_progress: FlexibleInt?
    let currentDay: FlexibleInt?
    let current_day: FlexibleInt?
    let campaignKey: FlexibleString?
    let campaign_key: FlexibleString?
    let rewards: [SignInRewardDTO]?
    let lastSuccessDate: FlexibleDate?
    let last_success_date: FlexibleDate?
    let serverTime: FlexibleDate?
    let server_time: FlexibleDate?
    let signed: FlexibleBool?
    let isSigned: FlexibleBool?
    let is_signed: FlexibleBool?
    let signedToday: FlexibleBool?
    let signed_today: FlexibleBool?
    let todayClaimed: FlexibleBool?
    let today_claimed: FlexibleBool?
    let todaySigned: FlexibleBool?
    let today_signed: FlexibleBool?
}

struct SignInWalletDTO: Decodable, Sendable {
    let coin: FlexibleInt?
    let balance: FlexibleInt?
    let todayCoin: FlexibleInt?
}

struct SignInClaimDTO: Decodable, Sendable {
    let rewardAmount: FlexibleInt?
    let balance: FlexibleInt?
    let coinBalance: FlexibleInt?
    let streakDays: FlexibleInt?
    let alreadyClaimed: FlexibleBool?
    let wallet: SignInWalletDTO?
    let signIn: SignInDetailDTO?
}

enum SignInMappers {
    static func detail(_ dto: SignInDetailDTO) -> SignInDetail {
        let status = firstNonEmpty([
            dto.status?.value,
            dto.signStatus?.value,
            dto.signedStatus?.value,
            dto.todayStatus?.value
        ]) ?? ""
        let alternateSigned = dto.signed?.value
            ?? dto.isSigned?.value
            ?? dto.is_signed?.value
            ?? dto.signedToday?.value
            ?? dto.signed_today?.value
            ?? dto.todayClaimed?.value
            ?? dto.today_claimed?.value
            ?? dto.todaySigned?.value
            ?? dto.today_signed?.value
            ?? false
        return SignInDetail(
            enabled: dto.enabled?.value ?? true,
            title: firstNonEmpty([dto.title?.value]) ?? "每日签到",
            subtitle: firstNonEmpty([dto.subTitle?.value, dto.sub_title?.value]) ?? "",
            status: status,
            buttonText: firstNonEmpty([dto.buttonText?.value, dto.button_text?.value]) ?? "",
            buttonAction: firstNonEmpty([dto.buttonAction?.value, dto.button_action?.value]) ?? "",
            claimable: dto.claimable?.value ?? false,
            claimed: dto.claimed?.value ?? false,
            progress: dto.progress?.value ?? 0,
            totalProgress: dto.totalProgress?.value ?? dto.total_progress?.value ?? 0,
            currentDay: dto.currentDay?.value ?? dto.current_day?.value ?? 0,
            campaignKey: firstNonEmpty([dto.campaignKey?.value, dto.campaign_key?.value]) ?? "",
            rewards: (dto.rewards ?? []).map { reward in
                SignInDay(
                    day: reward.resolvedDay,
                    rewardAmount: reward.resolvedRewardAmount,
                    claimed: reward.claimed?.value ?? false,
                    claimable: reward.claimable?.value ?? false
                )
            },
            lastSuccessDate: dto.lastSuccessDate?.date ?? dto.last_success_date?.date,
            serverTime: dto.serverTime?.date ?? dto.server_time?.date,
            alternateSigned: alternateSigned
        )
    }

    static func claimResult(_ dto: SignInClaimDTO) -> SignInClaimResult {
        let wallet = dto.wallet
        return SignInClaimResult(
            rewardAmount: dto.rewardAmount?.value ?? wallet?.todayCoin?.value ?? 0,
            balance: dto.balance?.value ?? dto.coinBalance?.value ?? wallet?.coin?.value ?? wallet?.balance?.value,
            streakDays: dto.streakDays?.value,
            alreadyClaimed: dto.alreadyClaimed?.value ?? false,
            detail: dto.signIn.map(detail)
        )
    }

    private static func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}
