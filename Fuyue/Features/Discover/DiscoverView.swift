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
            channelBar
            content
        }
        .background(FuyueColor.background)
        .navigationTitle("发现")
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

    private var channelBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HomeChannel.allCases, id: \.self) { channel in
                    channelButton(channel)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private func channelButton(_ channel: HomeChannel) -> some View {
        let isSelected = viewModel.selectedChannel == channel
        return Button {
            Task {
                await viewModel.select(channel, api: environment.api)
            }
        } label: {
            Text(channel.displayName)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .foregroundStyle(isSelected ? .white : .primary)
                .background(
                    Capsule()
                        .fill(isSelected ? FuyueColor.accent : Color(uiColor: .secondarySystemFill))
                )
        }
        .buttonStyle(.plain)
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
                LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
                    ForEach(state.books) { book in
                        NavigationLink(value: BookRoute(bookID: book.id)) {
                            BookCardView(book: book)
                        }
                        .buttonStyle(.plain)
                        .onAppear {
                            if book.id == state.books.last?.id {
                                Task {
                                    await viewModel.loadNextPage(api: environment.api)
                                }
                            }
                        }
                    }
                }
                .padding(16)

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
