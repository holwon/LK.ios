import SwiftUI

struct RatingSectionView: View {
    let viewModel: RatingViewModel
    var initialSummary: RatingSummary?
    let isGuest: Bool
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    var bookTitle: String?

    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var effectiveSummary: RatingSummary? {
        viewModel.summary ?? initialSummary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            RatingSummaryView(
                summary: effectiveSummary,
                accessibilityIdentifier: "book-rating-summary"
            )
            .padding(.vertical, LKSSpacing.xs)

            ratingStatus

            actionButtons
        }
        .task {
            await viewModel.loadIfNeeded(api: api, cache: cache)
        }
        .sheet(item: sheetRouteBinding) { route in
            switch route {
            case .login:
                LoginView()
            case .rating:
                RatingSheetView(
                    viewModel: viewModel,
                    api: api,
                    cache: cache,
                    bookTitle: bookTitle
                )
            case .list:
                RatingListView(
                    viewModel: viewModel,
                    isGuest: isGuest,
                    api: api,
                    cache: cache,
                    imageCache: imageCache,
                    onClose: { viewModel.setSheetRoute(nil, isAuthenticated: sessionManager.isAuthenticated) }
                )
            }
        }
        .onChange(of: sessionManager.state) { oldState, newState in
            switch newState {
            case .authenticated:
                guard viewModel.hasPendingAction else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    await viewModel.resumePendingAction(api: api, cache: cache)
                }
            case .guest:
                if case .authenticated = oldState {
                    Task {
                        await viewModel.handleGuestState(api: api, cache: cache)
                    }
                }
            case .restoring:
                break
            }
        }
    }

    @ViewBuilder
    private var ratingStatus: some View {
        if viewModel.hasRated, !isGuest, let stars = viewModel.myStars {
            HStack(spacing: LKSSpacing.xs) {
                ForEach(1...5, id: \.self) { index in
                    Image(systemName: index <= stars ? "star.fill" : "star")
                        .font(LKSFont.caption)
                        .foregroundStyle(index <= stars ? LKSColor.star : LKSColor.outline)
                }
                Text("已评分 · 不可重复评分")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("已评分 \(stars) 星，不可重复评分")
            .accessibilityIdentifier("book-rating-status")
        }
    }

    private var actionButtons: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: LKSSpacing.sm))
            : AnyLayout(HStackLayout(spacing: LKSSpacing.sm))

        return layout {
            Button {
                viewModel.openRating(isGuest: isGuest)
            } label: {
                Text(primaryButtonTitle)
            }
            .buttonStyle(LKSSecondaryButtonStyle())
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .accessibilityHint(isGuest ? "登录后给本书评分" : (viewModel.hasRated ? "查看我的评分" : "打开评分面板"))
            .accessibilityIdentifier("book-rating-action")

            Button {
                viewModel.openRatingList()
            } label: {
                Text(viewButtonTitle)
            }
            .buttonStyle(LKSOutlineButtonStyle())
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .accessibilityLabel(viewButtonAccessibilityLabel)
            .accessibilityIdentifier("book-rating-list-entry")
        }
    }

    private var primaryButtonTitle: String {
        if isGuest {
            return "登录后评分"
        }
        if viewModel.hasRated {
            return "我的评分"
        }
        return "给本书评分"
    }

    private var viewButtonTitle: String {
        if let summary = effectiveSummary, summary.count > 0 {
            return "查看评分 (\(summary.count))"
        }
        return "查看评分"
    }

    private var viewButtonAccessibilityLabel: String {
        "查看评分列表"
    }

    private var sheetRouteBinding: Binding<RatingViewModel.SheetRoute?> {
        Binding(
            get: { viewModel.sheetRoute },
            set: { viewModel.setSheetRoute($0, isAuthenticated: sessionManager.isAuthenticated) }
        )
    }
}
