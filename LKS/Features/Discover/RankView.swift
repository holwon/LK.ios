import SwiftUI

struct RankView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var viewModel = RankViewModel()

    var body: some View {
        VStack(spacing: 0) {
            sceneIndex
            content
        }
        .background(LKSColor.surface)
        .navigationTitle("排行榜")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadIfNeeded(api: environment.api)
        }
    }

    private var sceneIndex: some View {
        HStack(spacing: LKSSpacing.xl) {
            ForEach(RankScene.allCases, id: \.self) { scene in
                UnderlineTab(
                    title: scene.displayName,
                    isSelected: viewModel.selectedScene == scene
                ) {
                    Task {
                        await viewModel.select(scene, api: environment.api)
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .overlay(alignment: .bottom) {
            Rectangle().fill(LKSColor.outlineVariant).frame(height: 0.5)
        }
    }

    @ViewBuilder
    private var content: some View {
        let state = viewModel.state
        if state.books.isEmpty {
            switch state.phase {
            case .idle, .loading:
                ScrollView {
                    RankListSkeleton()
                        .padding(.bottom, 96)
                }
                .refreshable {
                    await viewModel.refresh(api: environment.api)
                }
            case .failed(let message):
                ErrorStateView(message: message) {
                    Task {
                        await viewModel.retry(api: environment.api)
                    }
                }
            case .loaded:
                ScrollView {
                    EmptyStateView(title: "暂无榜单", message: "榜单暂时没有内容", systemImage: "trophy")
                        .frame(minHeight: 420)
                }
                .refreshable {
                    await viewModel.refresh(api: environment.api)
                }
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(state.books.enumerated()), id: \.element.id) { index, book in
                        NavigationLink(value: AppRoute.bookDetail(bookID: book.id)) {
                            rankRow(index: index, book: book)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("rank-book-\(book.id)")
                        .onAppear {
                            if book.id == state.books.last?.id {
                                Task {
                                    await viewModel.loadNextPage(api: environment.api)
                                }
                            }
                        }

                        Rectangle()
                            .fill(LKSColor.outlineVariant)
                            .frame(height: 0.5)
                            .padding(.leading, LKSSpacing.screenMargin)
                    }

                    if let message = state.errorMessage {
                        VStack(spacing: LKSSpacing.sm) {
                            Text(message)
                                .font(LKSFont.caption)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                            Button("重试") {
                                Task {
                                    await viewModel.retry(api: environment.api)
                                }
                            }
                            .font(LKSFont.bodyMedium)
                            .foregroundStyle(LKSColor.primary)
                        }
                        .padding(.vertical, LKSSpacing.lg)
                    } else if state.hasNext {
                        RankListSkeleton(
                            rows: 2,
                            accessibilityLabel: "正在加载更多",
                            accessibilityIdentifier: "rank-loading-more"
                        )
                        .onAppear {
                            Task {
                                await viewModel.loadNextPage(api: environment.api)
                            }
                        }
                    }
                }
                .padding(.bottom, 96)
            }
            .refreshable {
                await viewModel.refresh(api: environment.api)
            }
        }
    }

    private func rankRow(index: Int, book: Book) -> some View {
        HStack(spacing: LKSSpacing.md) {
            Text("\(index + 1)")
                .font(.system(.headline).monospacedDigit())
                .foregroundStyle(index < 3 ? LKSColor.primary : LKSColor.onSurfaceVariant)
                .frame(width: 28, alignment: .leading)

            BookCoverView(url: book.coverURL)
                .frame(width: LKSSize.listCoverWidth)

            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                Text(book.title.isEmpty ? "未命名书籍" : book.title)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(book.authorName.isEmpty ? "未知作者" : book.authorName)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, LKSSpacing.md)
        .contentShape(Rectangle())
    }
}

private struct RankListSkeleton: View {
    var rows: Int = 7
    var accessibilityLabel: String = "正在加载排行榜"
    var accessibilityIdentifier: String = "rank-loading"

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { index in
                HStack(spacing: LKSSpacing.md) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(LKSColor.skeleton)
                        .frame(width: 16, height: 18)
                        .frame(width: 28, alignment: .leading)

                    RoundedRectangle(cornerRadius: LKSRadius.cover, style: .continuous)
                        .fill(LKSColor.skeleton)
                        .frame(
                            width: LKSSize.listCoverWidth,
                            height: LKSSize.listCoverWidth * 1.5
                        )

                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(LKSColor.skeleton)
                            .frame(width: Self.titleWidths[index % Self.titleWidths.count], height: 16)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(LKSColor.skeleton)
                            .frame(width: Self.authorWidths[index % Self.authorWidths.count], height: 12)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.md)

                Rectangle()
                    .fill(LKSColor.outlineVariant)
                    .frame(height: 0.5)
                    .padding(.leading, LKSSpacing.screenMargin)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    private static let titleWidths: [CGFloat] = [176, 132, 156, 184, 120, 146, 168]
    private static let authorWidths: [CGFloat] = [86, 70, 94, 78, 64, 90, 74]
}
