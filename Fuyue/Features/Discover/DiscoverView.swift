import SwiftUI

struct DiscoverView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var viewModel = DiscoverViewModel()

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            channelBar
            content
        }
        .background(FuyueColor.background)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    RankView()
                } label: {
                    Text("排行榜")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SearchView(historyStore: environment.searchHistoryStore)
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("搜索")
            }
        }
        .task {
            await viewModel.loadIfNeeded(api: environment.api)
        }
    }

    private var header: some View {
        Text("发现")
            .font(FuyueFont.pageTitle)
            .foregroundStyle(FuyueColor.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }

    private var channelBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 22) {
                ForEach(HomeChannel.allCases, id: \.self) { channel in
                    channelButton(channel)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(FuyueColor.hairline)
                .frame(height: 1)
        }
    }

    private func channelButton(_ channel: HomeChannel) -> some View {
        let isSelected = viewModel.selectedChannel == channel
        return Button {
            Task {
                await viewModel.select(channel, api: environment.api)
            }
        } label: {
            VStack(spacing: 7) {
                Text(channel.displayName)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? FuyueColor.ink : FuyueColor.secondaryInk)
                Rectangle()
                    .fill(isSelected ? FuyueColor.ink : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(channel.displayName)频道")
        .accessibilityIdentifier("channel-\(channel.rawValue)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
                    EmptyStateView(
                        title: "暂无内容",
                        message: "\(viewModel.selectedChannel.displayName)频道暂时没有书籍"
                    )
                    .frame(minHeight: 420)
                }
                .refreshable {
                    await viewModel.refresh(api: environment.api)
                }
            }
        } else {
            ScrollView {
                if let featured = state.books.first {
                    NavigationLink(value: BookRoute(bookID: featured.id)) {
                        FeaturedBookView(book: featured)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .accessibilityIdentifier("discover-featured-\(featured.id)")

                    Rectangle()
                        .fill(FuyueColor.hairline)
                        .frame(height: 1)
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                }

                LazyVGrid(columns: columns, alignment: .leading, spacing: 26) {
                    ForEach(Array(state.books.dropFirst())) { book in
                        NavigationLink(value: BookRoute(bookID: book.id)) {
                            BookCardView(book: book)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("discover-book-\(book.id)")
                        .onAppear {
                            if book.id == state.books.last?.id {
                                Task {
                                    await viewModel.loadNextPage(api: environment.api)
                                }
                            }
                        }
                    }
                }
                .padding(20)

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
}

private struct FeaturedBookView: View {
    let book: Book

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            BookCoverView(url: book.coverURL)
                .frame(width: 132)
                .shadow(color: .black.opacity(0.10), radius: 10, y: 5)

            VStack(alignment: .leading, spacing: 8) {
                Text(book.title.isEmpty ? "未命名书籍" : book.title)
                    .font(FuyueFont.bookTitleLarge)
                    .foregroundStyle(FuyueColor.ink)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                Text(book.authorName.isEmpty ? "未知作者" : book.authorName)
                    .font(FuyueFont.author)
                    .foregroundStyle(FuyueColor.secondaryInk)
                    .lineLimit(1)

                if !book.summary.isEmpty {
                    Text(book.summary)
                        .font(.callout)
                        .foregroundStyle(FuyueColor.secondaryInk)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Text("开始阅读")
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(FuyueColor.accent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title)，\(book.authorName)，开始阅读")
    }
}
