import SwiftUI

struct LibraryView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var viewModel = LibraryViewModel()
    @State private var showsLogin = false

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        @Bindable var viewModel = viewModel
        VStack(spacing: 0) {
            Text("书架")
                .font(FuyueFont.pageTitle)
                .foregroundStyle(FuyueColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)

            Picker("内容", selection: $viewModel.segment) {
                ForEach(LibraryViewModel.Segment.allCases) { segment in
                    Text(segment.rawValue).tag(segment)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .accessibilityIdentifier("library.segment")

            if sessionManager.state == .guest {
                guestBanner
            }

            content
        }
        .background(FuyueColor.background)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if viewModel.segment == .shelf {
                    Button {
                        viewModel.layout = viewModel.layout.toggled
                    } label: {
                        Image(systemName: viewModel.layout.systemImage)
                    }
                    .accessibilityLabel(viewModel.layout.accessibilityLabel)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if viewModel.isLoading {
                    ProgressView()
                }
            }
        }
        .task {
            await reload()
        }
        .onChange(of: sessionManager.state) { _, _ in
            Task {
                await reload()
            }
        }
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .overlay(alignment: .bottom) {
            feedbackToast
        }
        .alert("提示", isPresented: errorAlertBinding) {
            Button("好", role: .cancel) {
                viewModel.dismissError()
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.segment {
        case .shelf:
            shelfContent
        case .history:
            historyContent
        }
    }

    private var shelfContent: some View {
        VStack(spacing: 0) {
            filterBar

            if viewModel.isLoading && viewModel.shelf.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.filteredShelf.isEmpty {
                EmptyStateView(
                    title: viewModel.shelf.isEmpty ? "书架还是空的" : "没有符合条件的书",
                    message: viewModel.shelf.isEmpty
                        ? "在书籍详情页点击「加入书架」，收藏的书会出现在这里"
                        : "试试切换其他筛选条件",
                    systemImage: "books.vertical"
                )
            } else if viewModel.layout == .grid {
                shelfGrid
            } else {
                shelfList
            }
        }
    }

    private var historyContent: some View {
        Group {
            if viewModel.isLoading && viewModel.history.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.sortedHistory.isEmpty {
                EmptyStateView(
                    title: "还没有阅读记录",
                    message: "开始阅读后，最近读过的书会出现在这里",
                    systemImage: "clock.arrow.circlepath"
                )
            } else {
                historyList
            }
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryViewModel.ShelfFilter.allCases) { filter in
                    FilterChip(
                        title: filter.rawValue,
                        isSelected: viewModel.shelfFilter == filter,
                        accessibilityLabel: "\(filter.rawValue)筛选",
                        accessibilityIdentifier: "library.filter.\(filter.rawValue)"
                    ) {
                        viewModel.shelfFilter = filter
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
    }

    private var shelfGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
                ForEach(viewModel.filteredShelf) { record in
                    NavigationLink(value: BookRoute(bookID: record.bookID)) {
                        ShelfGridCell(record: record)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("移出书架", role: .destructive) {
                            Task {
                                await removeFromShelf(record.bookID)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private var shelfList: some View {
        List {
            ForEach(viewModel.filteredShelf) { record in
                NavigationLink(value: BookRoute(bookID: record.bookID)) {
                    ShelfRow(record: record)
                }
                .swipeActions(edge: .trailing) {
                    Button("移出", role: .destructive) {
                        Task {
                            await removeFromShelf(record.bookID)
                        }
                    }
                }
                .contextMenu {
                    Button("移出书架", role: .destructive) {
                        Task {
                            await removeFromShelf(record.bookID)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
    }

    private var historyList: some View {
        List {
            ForEach(viewModel.sortedHistory) { record in
                NavigationLink(value: BookRoute(bookID: record.bookID)) {
                    HistoryRow(record: record)
                }
                .swipeActions(edge: .trailing) {
                    Button("删除", role: .destructive) {
                        Task {
                            await deleteHistory(record.bookID)
                        }
                    }
                }
                .contextMenu {
                    Button("删除历史", role: .destructive) {
                        Task {
                            await deleteHistory(record.bookID)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
    }

    private var guestBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(sessionManager.notice ?? "游客模式")
                    .font(.footnote.weight(.semibold))
                Text("登录后可同步书架与阅读历史")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("登录") {
                showsLogin = true
            }
            .font(.footnote)
            .accessibilityIdentifier("library.login")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemBackground))
    }

    @ViewBuilder
    private var feedbackToast: some View {
        if let feedback = viewModel.feedback {
            Text(feedback)
                .font(.footnote)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
                .overlay {
                    if contrast == .increased {
                        Capsule().stroke(.primary, lineWidth: 1)
                    }
                }
                .shadow(radius: 6, y: 2)
                .padding(.bottom, 16)
                .transition(.opacity)
        }
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.dismissError()
                }
            }
        )
    }

    private func reload() async {
        await viewModel.load(
            store: environment.libraryStore,
            api: environment.api,
            isLoggedIn: sessionManager.isAuthenticated,
            onUnauthorized: { await sessionManager.handleSessionExpired() }
        )
    }

    private func removeFromShelf(_ bookID: Int) async {
        await viewModel.removeFromShelf(
            bookID: bookID,
            store: environment.libraryStore,
            api: environment.api,
            isLoggedIn: sessionManager.isAuthenticated,
            onUnauthorized: { await sessionManager.handleSessionExpired() }
        )
    }

    private func deleteHistory(_ bookID: Int) async {
        await viewModel.deleteHistory(
            bookID: bookID,
            store: environment.libraryStore,
            api: environment.api,
            isLoggedIn: sessionManager.isAuthenticated,
            onUnauthorized: { await sessionManager.handleSessionExpired() }
        )
    }
}

private struct ShelfGridCell: View {
    let record: ShelfRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BookCoverView(url: record.coverURL)

            Text(record.title.isEmpty ? "未命名书籍" : record.title)
                .font(FuyueFont.bookTitle)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Text(record.authorName.isEmpty ? "未知作者" : record.authorName)
                .font(FuyueFont.author)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            RecordBadges(record: record)

            if record.progressPercent > 0, !record.isFinished {
                ProgressView(value: min(max(record.progressPercent, 0), 1))
                    .tint(FuyueColor.accent)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(record.title.isEmpty ? "未命名书籍" : record.title)，\(record.authorName.isEmpty ? "未知作者" : record.authorName)")
        .accessibilityValue(record.progressPercent > 0 && !record.isFinished ? "已读 \(Int(record.progressPercent * 100))%" : "")
        .accessibilityHint("打开书籍详情")
    }
}

private struct ShelfRow: View {
    let record: ShelfRecord

    var body: some View {
        HStack(spacing: 12) {
            BookCoverView(url: record.coverURL)
                .frame(width: 52, height: 78)

            VStack(alignment: .leading, spacing: 4) {
                Text(record.title.isEmpty ? "未命名书籍" : record.title)
                    .font(FuyueFont.bookTitle)
                    .lineLimit(1)
                Text(record.authorName.isEmpty ? "未知作者" : record.authorName)
                    .font(FuyueFont.author)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                RecordBadges(record: record)
                if record.progressPercent > 0, !record.isFinished {
                    Text("已读 \(Int(record.progressPercent * 100))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(record.title.isEmpty ? "未命名书籍" : record.title)，\(record.authorName.isEmpty ? "未知作者" : record.authorName)")
        .accessibilityValue(record.progressPercent > 0 ? "已读 \(Int(record.progressPercent * 100))%" : "")
        .accessibilityHint("打开书籍详情")
    }
}

private struct HistoryRow: View {
    let record: HistoryRecord

    var body: some View {
        HStack(spacing: 12) {
            BookCoverView(url: record.coverURL)
                .frame(width: 52, height: 78)

            VStack(alignment: .leading, spacing: 4) {
                Text(record.title.isEmpty ? "未命名书籍" : record.title)
                    .font(FuyueFont.bookTitle)
                    .lineLimit(1)
                if !record.chapterTitle.isEmpty {
                    Text(record.chapterTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(spacing: 8) {
                    Text(record.lastReadAt, format: .relative(presentation: .named))
                    if record.progressPercent > 0 {
                        Text("已读 \(Int(record.progressPercent * 100))%")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(record.title.isEmpty ? "未命名书籍" : record.title)，\(record.chapterTitle)")
        .accessibilityValue(record.progressPercent > 0 ? "已读 \(Int(record.progressPercent * 100))%" : "")
        .accessibilityHint("打开书籍详情")
    }
}

private struct RecordBadges: View {
    let record: ShelfRecord

    var body: some View {
        HStack(spacing: 6) {
            if record.isFinished {
                badge("已读", color: .green)
            }
            if record.isCached {
                badge("已缓存", color: FuyueColor.accent)
            }
        }
    }

    private func badge(_ title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(title)
                .font(.caption2)
                .foregroundStyle(color)
        }
    }
}
