import SwiftUI

enum SignInRewardState {
    case claimed
    case claimable
    case locked

    var title: String {
        switch self {
        case .claimed: "已领"
        case .claimable: "可领"
        case .locked: "未到"
        }
    }

    var accessibilityText: String {
        switch self {
        case .claimed: "已领取"
        case .claimable: "可领取"
        case .locked: "未到"
        }
    }
}

enum SignInLayout {
    static func rewardColumns(
        dynamicTypeSize: DynamicTypeSize,
        horizontalSizeClass: UserInterfaceSizeClass?
    ) -> [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return Array(repeating: GridItem(.flexible(), spacing: LKSSpacing.sm), count: 2)
        }
        if horizontalSizeClass == .regular {
            return Array(repeating: GridItem(.flexible(), spacing: LKSSpacing.sm), count: 7)
        }
        return Array(repeating: GridItem(.flexible(), spacing: LKSSpacing.sm), count: 4)
    }
}

struct SignInCoinMark: View {
    var size: CGFloat = 16
    private static let glyphColor = Color(red: 0x20 / 255, green: 0x21 / 255, blue: 0x24 / 255)

    var body: some View {
        ZStack {
            Circle()
                .fill(LKSColor.star)
            Circle()
                .strokeBorder(Color.black.opacity(0.16), lineWidth: max(0.5, size * 0.06))
            Text("C")
                .font(.system(size: size * 0.58, weight: .heavy, design: .rounded))
                .foregroundStyle(Self.glyphColor)
                .offset(y: -size * 0.02)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct SignInStamp: View {
    let signed: Bool
    let day: Int
    var size: CGFloat = 78

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(signed ? LKSColor.primary : LKSColor.outline, lineWidth: 2)
            Circle()
                .strokeBorder((signed ? LKSColor.primary : LKSColor.outline).opacity(0.35), lineWidth: 1)
                .padding(5)
            VStack(spacing: 1) {
                if signed {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.26, weight: .bold))
                    Text("已签")
                        .font(.system(size: size * 0.15, weight: .semibold))
                } else {
                    Text("\(day)")
                        .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                    Text("待签")
                        .font(.system(size: size * 0.14, weight: .semibold))
                }
            }
            .foregroundStyle(signed ? LKSColor.primary : LKSColor.onSurfaceVariant)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(signed ? -4 : 0))
        .accessibilityHidden(true)
    }
}

struct SignInStatusCapsule: View {
    let state: SignInRewardState

    var body: some View {
        switch state {
        case .claimed:
            HStack(spacing: 2) {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(LKSColor.primary)
                Text(state.title)
                    .font(.system(.caption2, design: .default, weight: .semibold))
                    .foregroundStyle(LKSColor.onSurface)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(LKSColor.primaryContainer, in: Capsule())
        case .claimable:
            Text(state.title)
                .font(.system(.caption2, design: .default, weight: .semibold))
                .foregroundStyle(LKSColor.onPrimary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(LKSColor.primary, in: Capsule())
        case .locked:
            Text(state.title)
                .font(.system(.caption2, design: .default, weight: .medium))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(LKSColor.surface, in: Capsule())
        }
    }
}

struct SignInProgressSegments: View {
    let progress: Int
    let total: Int

    var body: some View {
        let count = max(total, 1)
        let filled = min(max(progress, 0), count)
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index < filled ? LKSColor.primary : LKSColor.outlineVariant)
                    .frame(height: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

struct SignInRewardTile: View {
    let day: SignInDay
    let isCurrent: Bool
    let isClaimableToday: Bool

    private var state: SignInRewardState {
        if day.claimed {
            return .claimed
        }
        if day.claimable || (isCurrent && isClaimableToday) {
            return .claimable
        }
        return .locked
    }

    var body: some View {
        VStack(spacing: 6) {
            Text("第 \(day.day) 天")
                .font(.system(.caption2, design: .default, weight: isCurrent ? .semibold : .medium))
                .foregroundStyle(isCurrent ? LKSColor.onSurface : LKSColor.onSurfaceVariant)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: 4) {
                SignInCoinMark(size: 14)
                Text("\(day.rewardAmount)")
                    .font(.system(.callout, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            SignInStatusCapsule(state: state)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .background(
            isCurrent ? LKSColor.primaryContainer : LKSColor.surfaceContainer,
            in: RoundedRectangle(cornerRadius: LKSRadius.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LKSRadius.card)
                .strokeBorder(isCurrent ? LKSColor.primary : Color.clear, lineWidth: 2)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("第 \(day.day) 天，\(day.rewardAmount) 轻币，\(state.accessibilityText)")
        .accessibilityIdentifier("sign-in.day.\(day.day)")
    }
}

struct SignInRulesDisclosure: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
                .overlay(LKSColor.outlineVariant)
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.subheadline)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .accessibilityHidden(true)
                    Text("签到规则")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sign-in.rules-toggle")
            .accessibilityValue(expanded ? "已展开" : "已收起")

            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text("每日可签到 1 次，领取当日轻币奖励。")
                    Text("7 日为一轮，奖励按当前轮次显示。")
                    Text("打开 App 时会自动检查并领取；自动签到失败时可在此页手动签到。")
                    Text("签到日期以服务器时间为准，已领取的奖励不会重复发放。")
                }
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)
                .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sign-in.rules")
    }
}

struct SignInCTAButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.86 : 1)
    }
}

struct SignInSkeletonView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.lg) {
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(LKSColor.skeleton)
                    .frame(width: 140, height: 26)
                RoundedRectangle(cornerRadius: 6)
                    .fill(LKSColor.skeleton)
                    .frame(width: 220, height: 16)
            }
            VStack(alignment: .leading, spacing: 12) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(LKSColor.skeleton)
                    .frame(width: 120, height: 22)
                RoundedRectangle(cornerRadius: 6)
                    .fill(LKSColor.skeleton)
                    .frame(width: 180, height: 18)
                RoundedRectangle(cornerRadius: 6)
                    .fill(LKSColor.skeleton)
                    .frame(height: 44)
                RoundedRectangle(cornerRadius: 6)
                    .fill(LKSColor.skeleton)
                    .frame(height: 6)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))

            VStack(alignment: .leading, spacing: 10) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(LKSColor.skeleton)
                    .frame(width: 88, height: 20)
                LazyVGrid(
                    columns: SignInLayout.rewardColumns(
                        dynamicTypeSize: dynamicTypeSize,
                        horizontalSizeClass: horizontalSizeClass
                    ),
                    spacing: LKSSpacing.sm
                ) {
                    ForEach(0..<7, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: LKSRadius.card)
                            .fill(LKSColor.skeleton)
                            .frame(height: 86)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正在加载签到状态…")
        .accessibilityIdentifier("sign-in.loading")
    }
}

struct SignInErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 38, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityHidden(true)
            Text("签到状态加载失败")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text(message)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: retry) {
                Text("重试")
                    .font(LKSFont.button)
                    .foregroundStyle(LKSColor.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: LKSSize.buttonHeight)
                    .background(LKSColor.primary, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, LKSSpacing.xs)
            .accessibilityIdentifier("sign-in.retry")
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sign-in.error-state")
    }
}

struct SignInEmptyStateView: View {
    let retry: () -> Void

    var body: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "calendar")
                .font(.system(size: 38, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityHidden(true)
            Text("暂无签到活动")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text("签到福利当前不可用。")
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button(action: retry) {
                Text("重试")
                    .font(LKSFont.button)
                    .foregroundStyle(LKSColor.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: LKSSize.buttonHeight)
                    .background(LKSColor.primary, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, LKSSpacing.xs)
            .accessibilityIdentifier("sign-in.retry")
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sign-in.empty-state")
    }
}
