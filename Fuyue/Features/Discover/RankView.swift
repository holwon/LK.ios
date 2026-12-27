import SwiftUI

struct RankView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var viewModel = RankViewModel()

    var body: some View {
        VStack(spacing: 0) {
            sceneIndex
            content
        }
        .background(FuyueColor.surface)
        .navigationTitle("排行榜")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadIfNeeded(api: environment.api)
        }
    }

    private var sceneIndex: some View {
        HStack(spacing: FuyueSpacing.xl) {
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
        .padding(.horizontal, FuyueSpacing.screenMargin)
        .overlay(alignment: .bottom) {
            Rectangle().fill(FuyueColor.outlineVariant).frame(height: 0.5)
        }
    }

    @ViewBuilder
    private var content: some View {
        let state = viewModel.state
        if state.books.isEmpty {
            switch state.phase {
            case .idle, .loading:
                ScrollView {
                    SkeletonGrid()
                        .padding(FuyueSpacing.screenMargin)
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
                            .fill(FuyueColor.outlineVariant)
                            .frame(height: 0.5)
                            .padding(.leading, FuyueSpacing.screenMargin)
                    }
                }
                .padding(.bottom, 96)

                if let message = state.errorMessage {
                    VStack(spacing: FuyueSpacing.sm) {
                        Text(message)
                            .font(FuyueFont.caption)
                            .foregroundStyle(FuyueColor.onSurfaceVariant)
                        Button("重试") {
                            Task {
                                await viewModel.retry(api: environment.api)
                            }
                        }
                        .font(FuyueFont.bodyMedium)
                        .foregroundStyle(FuyueColor.primary)
                    }
                    .padding(.vertical, FuyueSpacing.lg)
                } else if state.hasNext {
                    ProgressView()
                        .padding(.vertical, FuyueSpacing.xl)
                        .onAppear {
                            Task {
                                await viewModel.loadNextPage(api: environment.api)
                            }
                        }
                }
            }
            .refreshable {
                await viewModel.refresh(api: environment.api)
            }
        }
    }

    private func rankRow(index: Int, book: Book) -> some View {
        HStack(spacing: FuyueSpacing.md) {
            Text("\(index + 1)")
                .font(.system(.headline).monospacedDigit())
                .foregroundStyle(index < 3 ? FuyueColor.primary : FuyueColor.onSurfaceVariant)
                .frame(width: 28, alignment: .leading)

            BookCoverView(url: book.coverURL)
                .frame(width: FuyueSize.listCoverWidth)

            VStack(alignment: .leading, spacing: FuyueSpacing.xs) {
                Text(book.title.isEmpty ? "未命名书籍" : book.title)
                    .font(FuyueFont.bodyMedium)
                    .foregroundStyle(FuyueColor.onSurface)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(book.authorName.isEmpty ? "未知作者" : book.authorName)
                    .font(FuyueFont.caption)
                    .foregroundStyle(FuyueColor.onSurfaceVariant)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, FuyueSpacing.screenMargin)
        .padding(.vertical, FuyueSpacing.md)
        .contentShape(Rectangle())
    }
}
