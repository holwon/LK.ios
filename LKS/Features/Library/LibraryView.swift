import SwiftUI

struct LibraryView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel = LibraryViewModel()
    @State private var showsLogin = false

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: LKSSpacing.gridColumn),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : 3
        )
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        VStack(spacing: 0) {
            segmentBar

            if sessionManager.state == .guest {
                guestBanner
            }

            content
        }
        .background(LKSColor.surface)
        .navigationTitle("书架")
        .navigationBarTitleDisplayMode(.large)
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

    private var segmentBar: some View {
        HStack(spacing: LKSSpacing.xl) {
            ForEach(LibraryViewModel.Segment.allCases) { segment in
                UnderlineTab(
                    title: segment.rawValue,
                    isSelected: viewModel.segment == segment,
                    accessibilityIdentifier: "library-segment-\(segment == .shelf ? "shelf" : "history")"
                ) {
                    viewModel.segment = segment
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
            HStack(spacing: LKSSpacing.sm) {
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
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.vertical, LKSSpacing.md)
        }
    }

    private var shelfGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: LKSSpacing.gridRow) {
                ForEach(viewModel.filteredShelf) { record in
                    NavigationLink(value: AppRoute.bookDetail(bookID: record.bookID)) {
                        ShelfGridCell(record: record)
                            .contextMenu {
                                Button("移出书架", role: .destructive) {
                                    Task {
                                        await removeFromShelf(record.bookID)
                                    }
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("library-book-\(record.bookID)")
                }
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.bottom, 96)
        }
    }

    private var shelfList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.filteredShelf) { record in
                    NavigationLink(value: AppRoute.bookDetail(bookID: record.bookID)) {
                        ShelfRow(record: record)
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button("移出书架", role: .destructive) {
                                    Task {
                                        await removeFromShelf(record.bookID)
                                    }
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("library-book-\(record.bookID)")
                    .padding(.horizontal, LKSSpacing.screenMargin)
                    .padding(.vertical, LKSSpacing.md)
                }
            }
            .padding(.bottom, 96)
        }
    }

    private var historyList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.sortedHistory) { record in
                    NavigationLink(value: AppRoute.bookDetail(bookID: record.bookID)) {
                        HistoryRow(record: record)
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button("删除历史", role: .destructive) {
                                    Task {
                                        await deleteHistory(record.bookID)
                                    }
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("library-history-\(record.bookID)")
                    .padding(.horizontal, LKSSpacing.screenMargin)
                    .padding(.vertical, LKSSpacing.md)

                    Rectangle()
                        .fill(LKSColor.outlineVariant)
                        .frame(height: 0.5)
                        .padding(.leading, LKSSpacing.screenMargin + LKSSize.listCoverWidth + LKSSpacing.md)
                }
            }
            .padding(.bottom, 96)
        }
    }

    private var guestBanner: some View {
        HStack(spacing: LKSSpacing.md) {
            Image(systemName: "person.crop.circle")
                .foregroundStyle(LKSColor.onSurfaceVariant)

            VStack(alignment: .leading, spacing: 2) {
                Text(sessionManager.notice ?? "游客模式")
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.onSurface)
                Text("登录后可同步书架与阅读历史")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }

            Spacer()

            Button("登录") {
                showsLogin = true
            }
            .font(LKSFont.captionMedium)
            .foregroundStyle(LKSColor.primary)
            .accessibilityIdentifier("library.login")
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, LKSSpacing.md)
        .background(LKSColor.surfaceContainer)
    }

    @ViewBuilder
    private var feedbackToast: some View {
        if let feedback = viewModel.feedback {
            Text(feedback)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurface)
                .padding(.horizontal, LKSSpacing.lg)
                .padding(.vertical, LKSSpacing.md)
                .background(LKSColor.surfaceContainer, in: Capsule())
                .overlay {
                    if contrast == .increased {
                        Capsule().stroke(LKSColor.onSurface, lineWidth: 1)
                    }
                }
                .padding(.bottom, LKSSpacing.xl)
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
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottom) {
                BookCoverView(url: record.coverURL)
                if record.progressPercent > 0, !record.isFinished {
                    GeometryReader { proxy in
                        Rectangle()
                            .fill(LKSColor.primary)
                            .frame(width: proxy.size.width * min(max(record.progressPercent, 0), 1))
                    }
                    .frame(height: 3)
                    .background(LKSColor.outlineVariant)
                }
            }

            Text(record.title.isEmpty ? "未命名书籍" : record.title)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(2, reservesSpace: true)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, LKSSpacing.sm)

            Text(record.authorName.isEmpty ? "未知作者" : record.authorName)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .lineLimit(1)
                .padding(.top, LKSSpacing.xs)

            if record.isFinished || record.isCached {
                RecordBadges(record: record)
                    .padding(.top, LKSSpacing.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(record.title.isEmpty ? "未命名书籍" : record.title)，\(record.authorName.isEmpty ? "未知作者" : record.authorName)")
        .accessibilityValue(record.progressPercent > 0 && !record.isFinished ? "已读 \(Int(record.progressPercent * 100))%" : "")
        .accessibilityHint("打开书籍详情")
    }
}

private struct ShelfRow: View {
    let record: ShelfRecord

    var body: some View {
        HStack(spacing: LKSSpacing.md) {
            BookCoverView(url: record.coverURL)
                .frame(width: LKSSize.listCoverWidth)

            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                Text(record.title.isEmpty ? "未命名书籍" : record.title)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(2)
                Text(record.authorName.isEmpty ? "未知作者" : record.authorName)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(1)
                RecordBadges(record: record)
                if record.progressPercent > 0, !record.isFinished {
                    Text("已读 \(Int(record.progressPercent * 100))%")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
            }

            Spacer()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(record.title.isEmpty ? "未命名书籍" : record.title)，\(record.authorName.isEmpty ? "未知作者" : record.authorName)")
        .accessibilityValue(record.progressPercent > 0 ? "已读 \(Int(record.progressPercent * 100))%" : "")
        .accessibilityHint("打开书籍详情")
    }
}

private struct HistoryRow: View {
    let record: HistoryRecord

    var body: some View {
        HStack(spacing: LKSSpacing.md) {
            BookCoverView(url: record.coverURL)
                .frame(width: LKSSize.listCoverWidth)

            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                Text(record.title.isEmpty ? "未命名书籍" : record.title)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(2)
                if !record.chapterTitle.isEmpty {
                    Text(record.chapterTitle)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .lineLimit(1)
                }
                HStack(spacing: LKSSpacing.sm) {
                    Text(record.lastReadAt, format: .relative(presentation: .named))
                    if record.progressPercent > 0 {
                        Text("已读 \(Int(record.progressPercent * 100))%")
                    }
                }
                .font(LKSFont.badge)
                .foregroundStyle(LKSColor.onSurfaceVariant)
            }

            Spacer()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(record.title.isEmpty ? "未命名书籍" : record.title)，\(record.chapterTitle)")
        .accessibilityValue(record.progressPercent > 0 ? "已读 \(Int(record.progressPercent * 100))%" : "")
        .accessibilityHint("打开书籍详情")
    }
}

private struct RecordBadges: View {
    let record: ShelfRecord

    var body: some View {
        HStack(spacing: LKSSpacing.sm) {
            if record.isFinished {
                badge("已读", color: LKSColor.onSurfaceVariant)
            }
            if record.isCached {
                badge("已缓存", color: LKSColor.primary)
            }
        }
    }

    private func badge(_ title: String, color: Color) -> some View {
        Text(title)
            .font(LKSFont.badge)
            .foregroundStyle(color)
    }
}
