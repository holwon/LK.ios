import SwiftUI

struct UserProfileView: View {
    let uid: Int
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel: UserProfileViewModel
    @State private var feedbackPresented = false
    @State private var dmDestination: DMDestination?

    init(uid: Int) {
        self.uid = uid
        _viewModel = State(initialValue: UserProfileViewModel(uid: uid))
    }

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: LKSSpacing.gridColumn),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : 3
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch viewModel.homePhase {
                case .idle, .loading:
                    if viewModel.user == nil {
                        VStack(spacing: LKSSpacing.md) {
                            ProgressView()
                            Text("正在加载主页…")
                                .font(LKSFont.caption)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                        }
                        .frame(maxWidth: .infinity, minHeight: 240)
                        .accessibilityIdentifier("profile-header-loading")
                    } else {
                        profileContent
                    }
                case .failed(let message):
                    if viewModel.user == nil {
                        ErrorStateView(message: message) {
                            Task {
                                await viewModel.retry(api: environment.api, cache: environment.communityCache)
                            }
                        }
                        .frame(minHeight: 320)
                        .accessibilityIdentifier("profile-header-error")
                    } else {
                        profileContent
                    }
                case .loaded:
                    profileContent
                }
            }
            .padding(.bottom, 96)
        }
        .background(LKSColor.surface)
        .navigationTitle("用户主页")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { followBar }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("user-profile-screen")
        .refreshable {
            await viewModel.refresh(api: environment.api, cache: environment.communityCache)
        }
        .task {
            viewModel.applyViewerUID(sessionManager.session?.uid)
            await viewModel.loadIfNeeded(api: environment.api, cache: environment.communityCache)
        }
        .sheet(isPresented: loginSheetBinding) {
            LoginView()
        }
        .navigationDestination(item: $dmDestination) { destination in
            DMConversationView(peerUID: destination.uid, peerName: destination.name)
                .environment(environment)
        }
        .onChange(of: sessionManager.state) { _, newState in
            viewModel.applyViewerUID(sessionManager.session?.uid)
            if case .authenticated = newState, viewModel.hasPendingLoginAction {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    await viewModel.resumePendingActionAfterLogin(
                        api: environment.api,
                        cache: environment.communityCache
                    )
                    if await viewModel.resumePendingDMAfterLogin(
                        api: environment.api,
                        cache: environment.communityCache
                    ) {
                        dmDestination = DMDestination(
                            uid: uid,
                            name: viewModel.user?.displayName ?? "用户 \(uid)"
                        )
                    }
                }
            } else if viewModel.user != nil {
                Task {
                    await viewModel.retry(api: environment.api, cache: environment.communityCache)
                }
            }
        }
        .onChange(of: viewModel.feedbackMessage) { _, message in
            feedbackPresented = message != nil
        }
        .alert("提示", isPresented: $feedbackPresented) {
            Button("好", role: .cancel) {
                viewModel.clearFeedback()
            }
        } message: {
            Text(viewModel.feedbackMessage ?? "")
        }
    }

    @ViewBuilder
    private var profileContent: some View {
        headerSection
        segmentBar
        segmentContent
    }

    private var loginSheetBinding: Binding<Bool> {
        Binding(
            get: { viewModel.showsLoginSheet },
            set: { isPresented in
                if !isPresented {
                    viewModel.dismissLogin(isAuthenticated: sessionManager.isAuthenticated)
                }
            }
        )
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            HStack(alignment: .top, spacing: LKSSpacing.lg) {
                avatarView
                VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                    Text(viewModel.user?.displayName ?? "用户 \(uid)")
                        .font(LKSFont.sectionTitle)
                        .foregroundStyle(LKSColor.onSurface)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("profile-nickname")
                    if let levelText = viewModel.user?.levelText {
                        Text(levelText)
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.primary)
                            .padding(.horizontal, LKSSpacing.sm)
                            .padding(.vertical, 3)
                            .background(LKSColor.primaryContainer, in: Capsule())
                            .accessibilityLabel("等级 \(levelText)")
                            .accessibilityIdentifier("profile-level")
                    }
                }
                Spacer(minLength: 0)
            }

            if let signature = viewModel.user?.signature, !signature.isEmpty {
                Text(signature)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("profile-signature")
            }

            HStack(spacing: LKSSpacing.xl) {
                NavigationLink(value: AppRoute.followList(uid: uid, kind: .following)) {
                    countLabel(count: viewModel.user?.followingCount ?? 0, label: "关注")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关注 \(viewModel.user?.followingCount ?? 0)")
                .accessibilityIdentifier("profile-following-count")

                NavigationLink(value: AppRoute.followList(uid: uid, kind: .followers)) {
                    countLabel(count: viewModel.user?.followerCount ?? 0, label: "粉丝")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("粉丝 \(viewModel.user?.followerCount ?? 0)")
                .accessibilityIdentifier("profile-followers-count")
            }

            if let badges = viewModel.user?.badges, !badges.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: LKSSpacing.sm) {
                        ForEach(badges, id: \.self) { badge in
                            Text(badge)
                                .font(LKSFont.badge)
                                .foregroundStyle(LKSColor.onSurface)
                                .padding(.horizontal, LKSSpacing.sm)
                                .padding(.vertical, LKSSpacing.xs)
                                .background(LKSColor.surfaceContainer, in: Capsule())
                        }
                    }
                }
                .accessibilityIdentifier("profile-badges")
            }
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.lg)
        .padding(.bottom, LKSSpacing.md)
    }

    @ViewBuilder
    private var followBar: some View {
        if viewModel.canShowFollowButton {
            VStack(spacing: 0) {
                Rectangle()
                    .fill(LKSColor.outlineVariant)
                    .frame(height: 0.5)
                HStack(spacing: LKSSpacing.md) {
                    Button {
                        Task {
                            await viewModel.toggleFollow(
                                isGuest: environment.isGuest,
                                api: environment.api,
                                cache: environment.communityCache,
                                onUnauthorized: { await sessionManager.handleSessionExpired() }
                            )
                        }
                    } label: {
                        Text(viewModel.relation.followed ? "已关注" : "关注")
                    }
                    .buttonStyle(ProfileFollowButtonStyle(followed: viewModel.relation.followed))
                    .disabled(viewModel.isFollowInFlight)
                    .accessibilityLabel(viewModel.relation.followed ? "取消关注" : "关注")
                    .accessibilityValue(viewModel.relation.followed ? "已关注" : "未关注")
                    .accessibilityIdentifier("profile-follow-button")

                    if viewModel.canShowDMButton {
                        dmButton
                    }
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.sm)
                if viewModel.canShowDMButton, !environment.isGuest, !viewModel.relation.canDM {
                    Text(viewModel.dmDisabledReason)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, LKSSpacing.screenMargin)
                        .padding(.bottom, LKSSpacing.sm)
                        .accessibilityIdentifier("profile-dm-disabled-reason")
                }
            }
            .background(LKSColor.surface)
        }
    }

    @ViewBuilder
    private var dmButton: some View {
        switch viewModel.dmAction(isGuest: environment.isGuest) {
        case .login:
            Button("私信") {
                viewModel.handleDMTap(isGuest: true)
            }
            .buttonStyle(ProfileDMButtonStyle())
            .accessibilityLabel("私信")
            .accessibilityHint("登录后发送私信")
            .accessibilityIdentifier("profile-dm-button")
        case .openConversation:
            NavigationLink(
                value: AppRoute.dmConversation(
                    peerUID: uid,
                    peerName: viewModel.user?.displayName ?? "用户 \(uid)"
                )
            ) {
                Text("私信")
            }
            .buttonStyle(ProfileDMButtonStyle())
            .accessibilityLabel("私信")
            .accessibilityHint("进入与\(viewModel.user?.displayName ?? "对方")的私信会话")
            .accessibilityIdentifier("profile-dm-button")
        case .blocked(let reason):
            Button("私信") {
                viewModel.handleDMTap(isGuest: false)
            }
            .buttonStyle(ProfileDMButtonStyle())
            .accessibilityLabel("私信")
            .accessibilityHint(reason)
            .accessibilityIdentifier("profile-dm-button")
        }
    }

    private var avatarView: some View {
        ZStack {
            Circle()
                .fill(LKSColor.surfaceContainer)
            if viewModel.user?.avatarURL != nil {
                CachedAsyncImage(url: viewModel.user?.avatarURL, cache: environment.imageCache, contentMode: .fill)
                    .frame(width: 64, height: 64)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .frame(width: 64, height: 64)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(viewModel.user?.displayName ?? "用户")的头像")
        .accessibilityIdentifier("profile-avatar")
    }

    private func countLabel(count: Int, label: String) -> some View {
        HStack(spacing: LKSSpacing.xs) {
            Text("\(count)")
                .font(LKSFont.bodyMedium)
                .foregroundStyle(LKSColor.onSurface)
                .monospacedDigit()
            Text(label)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
        .contentShape(Rectangle())
    }

    private struct ProfileFollowButtonStyle: ButtonStyle {
        let followed: Bool

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(LKSFont.button)
                .foregroundStyle(followed ? LKSColor.primary : LKSColor.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(minHeight: LKSSize.buttonHeight)
                .padding(.horizontal, LKSSpacing.xl)
                .background(
                    followed ? LKSColor.surface : LKSColor.primary,
                    in: Capsule()
                )
                .overlay {
                    Capsule().stroke(followed ? LKSColor.outline : Color.clear, lineWidth: 1)
                }
                .opacity(configuration.isPressed ? 0.8 : 1)
        }
    }

    private struct ProfileDMButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(LKSFont.button)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.buttonHeight)
                .padding(.horizontal, LKSSpacing.xl)
                .background(LKSColor.surface, in: Capsule())
                .overlay {
                    Capsule().stroke(LKSColor.outline, lineWidth: 1)
                }
                .opacity(configuration.isPressed ? 0.8 : 1)
        }
    }

    private var segmentBar: some View {
        HStack(spacing: LKSSpacing.xl) {
            ForEach(UserProfileViewModel.Segment.allCases, id: \.self) { segment in
                UnderlineTab(
                    title: segment.title,
                    isSelected: viewModel.selectedSegment == segment,
                    accessibilityIdentifier: "profile-segment-\(segment.rawValue)"
                ) {
                    Task {
                        await viewModel.selectSegment(segment, api: environment.api, cache: environment.communityCache)
                    }
                }
            }
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LKSColor.outlineVariant)
                .frame(height: 0.5)
        }
    }

    @ViewBuilder
    private var segmentContent: some View {
        switch viewModel.selectedSegment {
        case .books:
            booksSegment
        case .dynamics:
            dynamicsSegment
        case .bookshelf:
            bookshelfSegment
        }
    }

    @ViewBuilder
    private var booksSegment: some View {
        switch viewModel.homePhase {
        case .idle, .loading:
            if viewModel.books.isEmpty {
                loadingPlaceholder(text: "正在加载作品…", id: "profile-books-loading")
            } else {
                booksGrid
            }
        case .failed(let message):
            if viewModel.books.isEmpty {
                errorPlaceholder(message: message, id: "profile-books-error") {
                    await viewModel.retry(api: environment.api, cache: environment.communityCache)
                }
            } else {
                booksGrid
            }
        case .loaded:
            if viewModel.books.isEmpty {
                emptyPlaceholder(title: "还没有发布作品", message: "该用户暂未发布书籍", id: "profile-books-empty")
            } else {
                booksGrid
            }
        }
    }

    private var booksGrid: some View {
        VStack(spacing: LKSSpacing.lg) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: LKSSpacing.gridRow) {
                ForEach(viewModel.books) { book in
                    NavigationLink(value: AppRoute.bookDetail(bookID: book.id)) {
                        BookCardView(book: book)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("profile-book-\(book.id)")
                    .onAppear {
                        if book.id == viewModel.books.last?.id {
                            Task {
                                await viewModel.loadMoreBooks(api: environment.api, cache: environment.communityCache)
                            }
                        }
                    }
                }
            }
            paginationFooter(
                isLoadingMore: viewModel.isLoadingMoreBooks,
                errorMessage: viewModel.booksLoadMoreError,
                hasMore: viewModel.booksHasMore,
                loadMoreId: "profile-books-load-more",
                retryId: "profile-books-load-more-retry",
                onLoadMore: { await viewModel.loadMoreBooks(api: environment.api, cache: environment.communityCache) }
            )
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.lg)
    }

    @ViewBuilder
    private var dynamicsSegment: some View {
        switch viewModel.dynamicsPhase {
        case .idle, .loading:
            if viewModel.dynamics.isEmpty {
                loadingPlaceholder(text: "正在加载动态…", id: "profile-dynamics-loading")
            } else {
                dynamicsList
            }
        case .failed(let message):
            if viewModel.dynamics.isEmpty {
                errorPlaceholder(message: message, id: "profile-dynamics-error") {
                    await viewModel.retryDynamics(api: environment.api, cache: environment.communityCache)
                }
            } else {
                dynamicsList
            }
        case .loaded:
            if viewModel.dynamics.isEmpty {
                emptyPlaceholder(title: "暂无动态", message: "该用户还没有发布动态", id: "profile-dynamics-empty")
            } else {
                dynamicsList
            }
        }
    }

    private var dynamicsList: some View {
        VStack(spacing: LKSSpacing.md) {
            ForEach(viewModel.dynamics) { item in
                DynamicSummaryCard(item: item)
                    .accessibilityIdentifier("profile-dynamic-\(item.id)")
            }
            paginationFooter(
                isLoadingMore: viewModel.isLoadingMoreDynamics,
                errorMessage: viewModel.dynamicsLoadMoreError,
                hasMore: viewModel.dynamicsHasMore,
                loadMoreId: "profile-dynamics-load-more",
                retryId: "profile-dynamics-load-more-retry",
                onLoadMore: { await viewModel.loadMoreDynamics(api: environment.api, cache: environment.communityCache) }
            )
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.lg)
    }

    @ViewBuilder
    private var bookshelfSegment: some View {
        switch viewModel.bookshelfPhase {
        case .idle, .loading:
            if viewModel.bookshelfBooks.isEmpty {
                loadingPlaceholder(text: "正在加载书架…", id: "profile-bookshelf-loading")
            } else {
                bookshelfContent
            }
        case .failed(let message):
            if viewModel.bookshelfBooks.isEmpty {
                errorPlaceholder(message: message, id: "profile-bookshelf-error") {
                    await viewModel.retryBookshelf(api: environment.api, cache: environment.communityCache)
                }
            } else {
                bookshelfContent
            }
        case .loaded:
            bookshelfContent
        }
    }

    @ViewBuilder
    private var bookshelfContent: some View {
        if !viewModel.bookshelfVisible {
            hiddenBookshelfView
        } else if viewModel.bookshelfBooks.isEmpty {
            VStack(spacing: 0) {
                if let refreshError = viewModel.bookshelfRefreshError {
                    refreshErrorBanner(refreshError) {
                        await viewModel.refreshBookshelf(api: environment.api, cache: environment.communityCache)
                    }
                }
                emptyPlaceholder(title: "公开书架是空的", message: "对方暂未公开收藏的书籍", id: "profile-bookshelf-empty")
            }
        } else {
            VStack(spacing: LKSSpacing.lg) {
                if let refreshError = viewModel.bookshelfRefreshError {
                    refreshErrorBanner(refreshError) {
                        await viewModel.refreshBookshelf(api: environment.api, cache: environment.communityCache)
                    }
                }
                LazyVGrid(columns: columns, alignment: .leading, spacing: LKSSpacing.gridRow) {
                    ForEach(viewModel.bookshelfBooks) { book in
                        NavigationLink(value: AppRoute.bookDetail(bookID: book.id)) {
                            BookCardView(book: book)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("profile-shelf-book-\(book.id)")
                        .onAppear {
                            if book.id == viewModel.bookshelfBooks.last?.id {
                                Task {
                                    await viewModel.loadMoreBookshelf(api: environment.api, cache: environment.communityCache)
                                }
                            }
                        }
                    }
                }
                paginationFooter(
                    isLoadingMore: viewModel.isLoadingMoreBookshelf,
                    errorMessage: viewModel.bookshelfLoadMoreError,
                    hasMore: viewModel.bookshelfHasMore,
                    loadMoreId: "profile-bookshelf-load-more",
                    retryId: "profile-bookshelf-load-more-retry",
                    onLoadMore: { await viewModel.loadMoreBookshelf(api: environment.api, cache: environment.communityCache) }
                )
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.top, LKSSpacing.lg)
        }
    }

    private var hiddenBookshelfView: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "lock.fill")
                .font(.system(size: 36))
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Text("公开书架不可见")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text(viewModel.bookshelfReason ?? "对方设置了公开书架不可见，暂时无法查看。")
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 240)
        .padding(.horizontal, LKSSpacing.xl)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile-bookshelf-hidden")
    }

    private func refreshErrorBanner(_ message: String, retry: @escaping () async -> Void) -> some View {
        HStack(spacing: LKSSpacing.sm) {
            Text(message)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Spacer(minLength: LKSSpacing.sm)
            Button("重试") {
                Task {
                    await retry()
                }
            }
            .font(LKSFont.captionMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.sm)
    }

    private func loadingPlaceholder(text: String, id: String) -> some View {
        VStack(spacing: LKSSpacing.md) {
            ProgressView()
            Text(text)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, minHeight: 220)
        .accessibilityIdentifier(id)
    }

    private func errorPlaceholder(message: String, id: String, retry: @escaping () async -> Void) -> some View {
        VStack(spacing: LKSSpacing.md) {
            Text(message)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button("重试") {
                Task {
                    await retry()
                }
            }
            .buttonStyle(LKSSecondaryButtonStyle())
            .frame(width: 140)
            .accessibilityIdentifier("\(id)-retry")
        }
        .frame(maxWidth: .infinity, minHeight: 220)
        .padding(.horizontal, LKSSpacing.screenMargin)
        .accessibilityIdentifier(id)
    }

    private func emptyPlaceholder(title: String, message: String, id: String) -> some View {
        VStack(spacing: LKSSpacing.sm) {
            Text(title)
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text(message)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    private func paginationFooter(
        isLoadingMore: Bool,
        errorMessage: String?,
        hasMore: Bool,
        loadMoreId: String,
        retryId: String,
        onLoadMore: @escaping () async -> Void
    ) -> some View {
        VStack(spacing: LKSSpacing.sm) {
            if isLoadingMore {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            } else if let errorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(errorMessage)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Button("重试") {
                        Task { await onLoadMore() }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(retryId)
                }
            } else if hasMore {
                Button("加载更多") {
                    Task { await onLoadMore() }
                }
                .font(LKSFont.bodyMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                .accessibilityIdentifier(loadMoreId)
            }
        }
    }
}

private struct DynamicSummaryCard: View {
    let item: DynamicItem
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?

    var body: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            NavigationLink(value: AppRoute.dynamicDetail(dynamicID: item.id)) {
                VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                    HStack(spacing: LKSSpacing.sm) {
                        ZStack {
                            Circle().fill(LKSColor.surfaceContainer)
                            if item.author.avatarURL != nil {
                                CachedAsyncImage(
                                    url: item.author.avatarURL,
                                    cache: environment?.imageCache,
                                    contentMode: .fill
                                )
                                .frame(width: 32, height: 32)
                                .clipShape(Circle())
                            } else {
                                Image(systemName: "person.fill")
                                    .font(.caption)
                                    .foregroundStyle(LKSColor.onSurfaceVariant)
                            }
                        }
                        .frame(width: 32, height: 32)
                        .accessibilityHidden(true)

                        Text(item.author.displayName)
                            .font(LKSFont.bodyMedium)
                            .foregroundStyle(LKSColor.onSurface)
                        Spacer(minLength: LKSSpacing.sm)
                        if let time = CommentTimeFormatter.string(from: item.time) {
                            Text(time)
                                .font(LKSFont.badge)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                        }
                    }

                    if !item.content.isEmpty {
                        Text(item.content)
                            .font(LKSFont.body)
                            .foregroundStyle(LKSColor.onSurface)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !item.media.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: LKSSpacing.sm) {
                                ForEach(item.media) { media in
                                    CachedAsyncImage(
                                        url: media.url,
                                        cache: environment?.imageCache,
                                        contentMode: .fill
                                    )
                                    .frame(width: 120, height: 120)
                                    .clipShape(RoundedRectangle(cornerRadius: LKSRadius.cover, style: .continuous))
                                    .accessibilityLabel("动态图片")
                                }
                            }
                        }
                    }

                    if !item.topics.isEmpty {
                        HStack(spacing: LKSSpacing.sm) {
                            ForEach(item.topics.prefix(4)) { topic in
                                Text("#\(topic.name)")
                                    .font(LKSFont.badge)
                                    .foregroundStyle(LKSColor.primary)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-dynamic-detail-\(item.id)")
            .accessibilityHint("查看动态详情")

            if let book = item.bookReference {
                NavigationLink(value: AppRoute.bookDetail(bookID: book.bookID)) {
                    HStack(spacing: LKSSpacing.md) {
                        BookCoverView(url: book.coverURL)
                            .frame(width: 36)
                        Text(book.title.isEmpty ? "关联书籍" : book.title)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurface)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    .padding(LKSSpacing.sm)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .background(LKSColor.surface, in: RoundedRectangle(cornerRadius: LKSRadius.cover, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile-dynamic-book-\(book.bookID)")
            }
        }
        .padding(LKSSpacing.md)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous))
    }
}

private struct DMDestination: Identifiable, Hashable {
    let uid: Int
    let name: String

    var id: Int { uid }
}
