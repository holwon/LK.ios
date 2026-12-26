import SwiftUI

struct RankView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var viewModel = RankViewModel()

    var body: some View {
        VStack(spacing: 0) {
            Picker("榜单", selection: sceneBinding) {
                ForEach(RankScene.allCases, id: \.self) { scene in
                    Text(scene.displayName).tag(scene)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            content
        }
        .background(FuyueColor.background)
        .navigationTitle("排行榜")
        .task {
            await viewModel.loadIfNeeded(api: environment.api)
        }
    }

    private var sceneBinding: Binding<RankScene> {
        Binding(
            get: { viewModel.selectedScene },
            set: { scene in
                Task {
                    await viewModel.select(scene, api: environment.api)
                }
            }
        )
    }

    @ViewBuilder
    private var content: some View {
        let state = viewModel.state
        if state.books.isEmpty {
            switch state.phase {
            case .idle, .loading:
                ScrollView {
                    SkeletonGrid()
                        .padding(16)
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
                        NavigationLink(value: BookRoute(bookID: book.id)) {
                            rankRow(index: index, book: book)
                        }
                        .buttonStyle(.plain)
                        .onAppear {
                            if book.id == state.books.last?.id {
                                Task {
                                    await viewModel.loadNextPage(api: environment.api)
                                }
                            }
                        }

                        Divider()
                            .padding(.leading, 16)
                    }
                }
                .padding(.vertical, 4)

                if let message = state.errorMessage {
                    VStack(spacing: 8) {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button("重试") {
                            Task {
                                await viewModel.retry(api: environment.api)
                            }
                        }
                    }
                    .padding(.vertical, 16)
                } else if state.hasNext {
                    ProgressView()
                        .padding(.vertical, 20)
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
        HStack(spacing: 12) {
            Text("\(index + 1)")
                .font(.title3.monospacedDigit().bold())
                .foregroundStyle(index < 3 ? FuyueColor.accent : .secondary)
                .frame(width: 34, alignment: .leading)

            BookCoverView(url: book.coverURL)
                .frame(width: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(book.title.isEmpty ? "未命名书籍" : book.title)
                    .font(FuyueFont.bookTitle)
                    .lineLimit(2)
                Text(book.authorName.isEmpty ? "未知作者" : book.authorName)
                    .font(FuyueFont.author)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}
