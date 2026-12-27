import SwiftUI

struct DynamicDetailView: View {
    let dynamicID: Int
    @Environment(AppEnvironment.self) private var environment
    @State private var viewModel: DynamicDetailViewModel

    init(dynamicID: Int) {
        self.dynamicID = dynamicID
        _viewModel = State(initialValue: DynamicDetailViewModel(dynamicID: dynamicID))
    }

    var body: some View {
        ScrollView {
            if let item = viewModel.item {
                detailContent(item)
            } else {
                switch viewModel.phase {
                case .idle, .loading:
                    VStack(spacing: LKSSpacing.md) {
                        ProgressView()
                        Text("正在加载动态…")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    .frame(maxWidth: .infinity, minHeight: 320)
                    .accessibilityIdentifier("dynamic-detail-loading")
                case .failed(let message):
                    ErrorStateView(message: message) {
                        Task {
                            await viewModel.retry(
                                api: environment.api,
                                cache: environment.communityCache
                            )
                        }
                    }
                    .frame(minHeight: 420)
                    .accessibilityIdentifier("dynamic-detail-error")
                case .loaded:
                    EmptyStateView(
                        title: "暂无动态",
                        message: "这条动态可能已被删除",
                        systemImage: "bubble.left.and.bubble.right"
                    )
                    .frame(minHeight: 420)
                    .accessibilityIdentifier("dynamic-detail-empty")
                }
            }
        }
        .background(LKSColor.surface)
        .navigationTitle("动态详情")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("dynamic-detail-screen")
        .refreshable {
            await viewModel.refresh(api: environment.api, cache: environment.communityCache)
        }
        .task {
            await viewModel.loadIfNeeded(api: environment.api, cache: environment.communityCache)
        }
    }

    private func detailContent(_ item: DynamicItem) -> some View {
        let prefix = "dynamic-detail-\(item.id)"
        return VStack(alignment: .leading, spacing: LKSSpacing.lg) {
            DynamicAuthorHeader(item: item, identifierPrefix: prefix, avatarSize: 48)
            if let refreshError = viewModel.refreshError {
                Text("刷新失败：\(refreshError)")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .accessibilityIdentifier("dynamic-detail-refresh-error")
            }
            if !item.title.isEmpty, item.title != item.content {
                Text(item.title)
                    .font(LKSFont.sectionTitle)
                    .foregroundStyle(LKSColor.onSurface)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("dynamic-detail-title")
            }
            if !item.content.isEmpty {
                CommentTextView(
                    content: item.content,
                    emojis: viewModel.emojiCatalog,
                    imageCache: environment.imageCache
                )
                .accessibilityIdentifier("dynamic-detail-body")
            }
            if !item.media.isEmpty {
                DynamicImageGrid(
                    media: item.media,
                    imageCache: environment.imageCache,
                    identifierPrefix: "\(prefix)-image"
                )
            }
            if !item.topics.isEmpty {
                DynamicTopicTagsView(topics: item.topics)
            }
            if let book = item.bookReference {
                DynamicBookCard(book: book, identifierPrefix: "dynamic-detail-book")
            }
            Divider()
                .overlay(LKSColor.outlineVariant)
            DynamicInteractionBar(item: item, identifierPrefix: prefix)
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.md)
        .padding(.bottom, 96)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
