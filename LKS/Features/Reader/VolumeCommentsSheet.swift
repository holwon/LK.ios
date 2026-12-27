import SwiftUI

struct VolumeCommentsSheet: View {
    let coordinator: VolumeCommentsCoordinator
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dismiss) private var dismiss
    @State private var navigationPath: [AppRoute] = []

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if let viewModel = coordinator.currentViewModel {
                    commentsContent(viewModel)
                } else {
                    ProgressView("正在加载评论…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(LKSColor.surface)
            .navigationTitle(coordinator.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("volume-comments-done")
                }
            }
            .appRoutes(environment: environment)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("volume-comments-sheet")
        .task {
            await coordinator.loadIfNeeded(api: api, cache: cache)
        }
    }

    private func commentsContent(_ viewModel: BookCommentsViewModel) -> some View {
        ScrollView {
            BookCommentsView(
                viewModel: viewModel,
                isGuest: sessionManager.session == nil,
                api: api,
                cache: cache,
                imageCache: imageCache,
                onAuthorTap: { author in
                    guard author.uid > 0 else { return }
                    navigationPath.append(.userProfile(uid: author.uid))
                }
            )
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.top, LKSSpacing.md)
            .padding(.bottom, LKSSpacing.xl)
        }
        .refreshable {
            await viewModel.refresh(api: api, cache: cache)
        }
        .overlay(alignment: .bottom) {
            feedbackToast(viewModel)
        }
    }

    @ViewBuilder
    private func feedbackToast(_ viewModel: BookCommentsViewModel) -> some View {
        if let message = viewModel.feedbackMessage {
            LKSToast(message: message)
                .accessibilityIdentifier("volume-comments-feedback")
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(2.2))
                    guard !Task.isCancelled else {
                        return
                    }
                    viewModel.clearFeedback()
                }
        }
    }
}
