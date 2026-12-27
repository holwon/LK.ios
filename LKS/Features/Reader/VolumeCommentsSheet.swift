import SwiftUI

struct VolumeCommentsSheet: View {
    let coordinator: VolumeCommentsCoordinator
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?

    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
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
                    .frame(minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("volume-comments-done")
                }
            }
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
                imageCache: imageCache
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
            Text(message)
                .font(LKSFont.captionMedium)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.black.opacity(0.78), in: Capsule())
                .padding(.bottom, LKSSpacing.lg)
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
