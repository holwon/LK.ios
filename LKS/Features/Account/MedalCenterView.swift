import SwiftUI

struct MedalBadgeStrip: View {
    let badges: [MedalBadge]
    var limit: Int = MedalCenter.defaultEquippedLimit
    var imageCache: ImageCache? = nil
    var size: CGFloat = 24

    var body: some View {
        let visible = Array(badges.prefix(limit))
        if !visible.isEmpty {
            HStack(spacing: 4) {
                ForEach(visible, id: \.name) { badge in
                    if let url = badge.imageURL {
                        CachedAsyncImage(url: url, cache: imageCache, contentMode: .fit)
                            .frame(width: size, height: size)
                            .accessibilityLabel("勋章 \(badge.name)")
                    } else {
                        Text(badge.name)
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.star)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(LKSColor.star.opacity(0.15), in: Capsule())
                            .accessibilityLabel("勋章 \(badge.name)")
                    }
                }
            }
            .accessibilityIdentifier("medal-badge-strip")
        }
    }
}

struct MedalCenterView: View {
    private enum Segment: String, CaseIterable {
        case shop = "勋章商城"
        case equip = "勋章佩戴"
    }

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var center = MedalCenter()
    @State private var segment: Segment = .shop
    @State private var shopPage = 1
    @State private var pageCount = 1
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?
    @State private var feedback: String?
    @State private var confirmMedal: Medal?
    @State private var showsLogin = false

    var body: some View {
        Group {
            if !sessionManager.isAuthenticated {
                EmptyStateView(
                    title: "登录后查看勋章",
                    message: "佩戴勋章、领取任务奖励与兑换限定勋章需要登录",
                    systemImage: "rosette"
                )
                .padding()
            } else {
                VStack(spacing: 0) {
                    Picker("勋章分类", selection: $segment) {
                        ForEach(Segment.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, LKSSpacing.screenMargin)
                    .padding(.vertical, LKSSpacing.sm)
                    content
                }
            }
        }
        .navigationTitle("勋章中心")
        .navigationBarTitleDisplayMode(.inline)
        .background(LKSColor.surface)
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .confirmationDialog(
            "兑换勋章",
            isPresented: Binding(
                get: { confirmMedal != nil },
                set: { if !$0 { confirmMedal = nil } }
            ),
            presenting: confirmMedal
        ) { medal in
            Button("确认兑换") {
                Task { await exchange(medal) }
            }
            .accessibilityIdentifier("medal-exchange-confirm")
            Button("取消", role: .cancel) {}
        } message: { medal in
            Text("兑换「\(medal.name)」需要 \(medal.price ?? 0) 轻币")
        }
        .overlay(alignment: .bottom) {
            if let feedback {
                LKSToast(message: feedback)
                    .task(id: feedback) {
                        try? await Task.sleep(for: .seconds(2))
                        guard !Task.isCancelled else { return }
                        self.feedback = nil
                    }
            }
        }
        .task(id: sessionManager.isAuthenticated) {
            guard sessionManager.isAuthenticated else { return }
            await load()
        }
        .accessibilityIdentifier("medal-center-screen")
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView("正在加载勋章…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.lg) {
                    if let errorMessage {
                        Text(errorMessage)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                    }
                    switch segment {
                    case .equip: equipGrid
                    case .shop: shopGrid
                    }
                }
                .padding(LKSSpacing.screenMargin)
            }
        }
    }

    private var equipGrid: some View {
        let wearable = center.ownedMedals.isEmpty ? center.equippedMedals : center.ownedMedals
        return VStack(alignment: .leading, spacing: LKSSpacing.md) {
            Text("已佩戴 \(center.equippedCount) / \(center.equippedLimit)")
                .font(LKSFont.bodyMedium)
                .foregroundStyle(LKSColor.onSurfaceVariant)
            if !center.canEquipMore {
                Text("已达佩戴上限，请先卸下一枚勋章")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.star)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
                ForEach(wearable) { medal in
                    let isEquipped = medal.equipped
                    let canEquip = isEquipped || center.canEquipMore
                    medalCell(
                        medal,
                        action: canEquip ? {
                            Task { await toggle(medal, act: isEquipped ? .unequip : .equip) }
                        } : nil,
                        actionLabel: isEquipped ? "卸下" : (center.canEquipMore ? "佩戴" : nil)
                    )
                }
            }
            if wearable.isEmpty {
                EmptyStateView(title: "还没有可佩戴的勋章", message: "完成任务或兑换勋章后即可佩戴", systemImage: "rosette")
            }
        }
    }

    private var shopGrid: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.lg) {
            if !center.taskGroups.isEmpty {
                VStack(alignment: .leading, spacing: LKSSpacing.md) {
                    VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                        Text("任务勋章")
                            .font(LKSFont.sectionTitle)
                        Text("完成站内任务后领取")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    ForEach(center.taskGroups) { group in
                        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                            if !group.title.isEmpty {
                                Text(group.title)
                                    .font(LKSFont.bodyMedium)
                                    .foregroundStyle(LKSColor.onSurface)
                            }
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
                                ForEach(group.medals) { medal in
                                    medalCell(
                                        medal,
                                        action: medal.canClaim ? {
                                            Task { await claim(medal) }
                                        } : nil,
                                        actionLabel: medal.canClaim ? "领取" : medal.statusText
                                    )
                                }
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                Text("兑换勋章")
                    .font(LKSFont.sectionTitle)
                Text("使用轻币兑换并佩戴展示")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(center.shopMedals) { medal in
                        medalCell(medal, action: medal.canExchange ? {
                            confirmMedal = medal
                        } : nil, actionLabel: medal.canExchange ? "兑换" : medal.statusText)
                    }
                }
            }

            if pageCount > 1 {
                HStack(spacing: LKSSpacing.sm) {
                    Button("上一页") {
                        Task { await loadShopPage(max(1, shopPage - 1)) }
                    }
                    .disabled(shopPage <= 1 || isLoadingMore)
                    .accessibilityIdentifier("medal-shop-previous")
                    Spacer()
                    Text("第 \(shopPage) / \(pageCount) 页")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Spacer()
                    Button("下一页") {
                        Task { await loadShopPage(min(pageCount, shopPage + 1)) }
                    }
                    .disabled(shopPage >= pageCount || isLoadingMore)
                    .accessibilityIdentifier("medal-shop-next")
                }
            }
            if center.shopMedals.isEmpty, center.taskGroups.isEmpty {
                EmptyStateView(title: "兑换区暂无勋章", message: "稍后再来看看", systemImage: "rosette")
            }
        }
    }

    private func medalCell(_ medal: Medal, action: (() -> Void)?, actionLabel: String?) -> some View {
        VStack(spacing: LKSSpacing.sm) {
            if let url = medal.imageURL {
                CachedAsyncImage(url: url, cache: environment.imageCache, contentMode: .fit)
                    .frame(width: 56, height: 56)
            } else {
                Image(systemName: "rosette")
                    .font(.system(size: 32))
                    .foregroundStyle(LKSColor.star)
                    .frame(height: 56)
            }
            Text(medal.name)
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            if let condition = medal.conditionText {
                Text(condition)
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(2)
            }
            if let status = medal.statusText {
                Text(status)
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            if let action, let actionLabel {
                Button(actionLabel, action: action)
                    .font(LKSFont.captionMedium)
                    .buttonStyle(.borderedProminent)
                    .tint(LKSColor.primary)
                    .accessibilityIdentifier("medal-action-\(medal.id)")
            }
        }
        .padding(LKSSpacing.md)
        .frame(maxWidth: .infinity)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            let loaded = try await environment.api.myMedalCenter(page: 1, pageSize: 24)
            let owned: [Medal]
            do {
                owned = try await environment.api.myMedals()
            } catch {
                owned = loaded.ownedMedals
            }
            apply(loaded.withOwnedMedals(owned))
        } catch APIError.unauthorized {
            showsLogin = true
        } catch {
            errorMessage = (error as? APIError)?.userMessage ?? "勋章加载失败，请稍后重试"
        }
        isLoading = false
    }

    private func loadShopPage(_ page: Int) async {
        guard !isLoadingMore else { return }
        isLoadingMore = true
        errorMessage = nil
        do {
            let loaded = try await environment.api.myMedalCenter(page: page, pageSize: 24)
            apply(loaded.withOwnedMedals(center.ownedMedals))
        } catch {
            errorMessage = (error as? APIError)?.userMessage ?? "勋章加载失败"
        }
        isLoadingMore = false
    }

    private func apply(_ loaded: MedalCenter) {
        center = loaded
        shopPage = loaded.shopPage
        let size = max(loaded.shopPageSize, 1)
        let total = loaded.shopTotal ?? loaded.shopMedals.count
        pageCount = max(1, Int(ceil(Double(total) / Double(size))))
        if let coin = loaded.coinBalance {
            sessionManager.updateCoinBalance(coin)
        }
        sessionManager.updateMedalBadges(
            loaded.equippedMedals.map { MedalBadge(name: $0.name, imageURL: $0.imageURL) }
        )
    }

    private func toggle(_ medal: Medal, act: MedalToggleAction) async {
        do {
            try await environment.api.toggleMedal(medalID: medal.id, act: act)
            await load()
            feedback = act == .equip ? "已佩戴勋章" : "已卸下勋章"
        } catch {
            feedback = (error as? APIError)?.userMessage ?? "操作失败，请重试"
        }
    }

    private func claim(_ medal: Medal) async {
        do {
            try await environment.api.claimMedal(taskID: medal.id)
            await load()
            feedback = "已领取勋章"
        } catch {
            feedback = (error as? APIError)?.userMessage ?? "领取失败，请重试"
        }
    }

    private func exchange(_ medal: Medal) async {
        guard let goodsID = medal.goodsID ?? (medal.id.isEmpty ? nil : medal.id) else { return }
        do {
            try await environment.api.exchangeMedal(goodsID: goodsID)
            await load()
            feedback = "兑换成功"
        } catch {
            feedback = (error as? APIError)?.userMessage ?? "兑换失败，请重试"
        }
    }
}
