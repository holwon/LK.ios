import SwiftUI

@MainActor
@Observable
final class MentionCandidatesViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let uid: Int
    let pageSize: Int

    private(set) var phase: Phase = .idle
    private(set) var users: [FollowUser] = []
    private(set) var hasMore = false
    private(set) var isLoadingMore = false
    private(set) var loadMoreErrorMessage: String?

    private var currentPage = 0

    init(uid: Int, pageSize: Int = 50) {
        self.uid = uid
        self.pageSize = pageSize
    }

    var isEmpty: Bool {
        phase == .loaded && users.isEmpty
    }

    func filteredUsers(query: String) -> [FollowUser] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !keyword.isEmpty else {
            return users
        }
        return users.filter { user in
            user.displayName.lowercased().contains(keyword)
                || user.nickname.lowercased().contains(keyword)
        }
    }

    func loadIfNeeded(api: any APIClient, cache: CommunityCache) async {
        guard phase == .idle else {
            return
        }
        await load(api: api, cache: cache, forceRefresh: false)
    }

    func retry(api: any APIClient, cache: CommunityCache) async {
        await load(api: api, cache: cache, forceRefresh: true)
    }

    func loadMore(api: any APIClient, cache: CommunityCache) async {
        guard phase == .loaded, hasMore, !isLoadingMore else {
            return
        }
        isLoadingMore = true
        loadMoreErrorMessage = nil
        do {
            let page = try await fetch(page: currentPage + 1, api: api, cache: cache, forceRefresh: false)
            var seen = Set(users.map(\.uid))
            users.append(contentsOf: page.users.filter { seen.insert($0.uid).inserted })
            currentPage = max(page.page, currentPage + 1)
            hasMore = page.hasMore
            isLoadingMore = false
        } catch APIError.cancelled {
            isLoadingMore = false
        } catch let error as APIError {
            isLoadingMore = false
            loadMoreErrorMessage = error.userMessage
        } catch {
            isLoadingMore = false
            loadMoreErrorMessage = "加载更多失败，请重试"
        }
    }

    private func load(api: any APIClient, cache: CommunityCache, forceRefresh: Bool) async {
        phase = .loading
        loadMoreErrorMessage = nil
        do {
            let page = try await fetch(page: 1, api: api, cache: cache, forceRefresh: forceRefresh)
            users = page.users
            currentPage = max(page.page, 1)
            hasMore = page.hasMore
            phase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            phase = .failed(error.userMessage)
        } catch {
            phase = .failed("关注列表加载失败，请稍后重试")
        }
    }

    private func fetch(
        page: Int,
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async throws -> FollowPage {
        if !forceRefresh,
           let cached = await cache.followPage(
               kind: .following,
               uid: uid,
               page: page,
               pageSize: pageSize
           ) {
            return cached
        }
        let result = try await api.userFollowing(uid: uid, page: page, pageSize: pageSize)
        await cache.storeFollowPage(
            result,
            kind: .following,
            uid: uid,
            page: page,
            pageSize: pageSize
        )
        return result
    }
}

struct MentionPickerView: View {
    let query: String
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    let onSelect: (FollowUser) -> Void

    @State private var model: MentionCandidatesViewModel

    init(
        uid: Int,
        query: String,
        api: any APIClient,
        cache: CommunityCache,
        imageCache: ImageCache? = nil,
        onSelect: @escaping (FollowUser) -> Void
    ) {
        self.query = query
        self.api = api
        self.cache = cache
        self.imageCache = imageCache
        self.onSelect = onSelect
        _model = State(initialValue: MentionCandidatesViewModel(uid: uid))
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            content
        }
        .background(
            LKSColor.surfaceContainer,
            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
        )
        .task {
            await model.loadIfNeeded(api: api, cache: cache)
        }
        .accessibilityIdentifier("comment-composer-mention-panel")
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .idle, .loading:
            HStack(spacing: LKSSpacing.sm) {
                ProgressView()
                Text("正在加载关注列表…")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .padding(LKSSpacing.md)
            .accessibilityIdentifier("comment-composer-mention-loading")
        case .failed(let message):
            HStack(spacing: LKSSpacing.sm) {
                Text(message)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Spacer(minLength: LKSSpacing.sm)
                Button("重试") {
                    Task { await model.retry(api: api, cache: cache) }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("comment-composer-mention-retry")
            }
            .padding(LKSSpacing.md)
        case .loaded:
            if model.isEmpty {
                Text("还没有关注任何人，关注后可 @ 对方")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget, alignment: .leading)
                    .padding(LKSSpacing.md)
                    .accessibilityIdentifier("comment-composer-mention-empty")
            } else {
                let filtered = model.filteredUsers(query: query)
                if filtered.isEmpty {
                    Text("没有匹配的关注用户")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget, alignment: .leading)
                        .padding(LKSSpacing.md)
                        .accessibilityIdentifier("comment-composer-mention-no-match")
                } else {
                    ForEach(filtered) { user in
                        mentionRow(user)
                    }
                }
                if model.hasMore {
                    loadMoreRow
                }
            }
        }
    }

    private func mentionRow(_ user: FollowUser) -> some View {
        Button {
            onSelect(user)
        } label: {
            HStack(spacing: LKSSpacing.sm) {
                ZStack {
                    Circle().fill(LKSColor.surface)
                    if user.avatarURL != nil {
                        CachedAsyncImage(url: user.avatarURL, cache: imageCache, contentMode: .fill)
                            .frame(width: 32, height: 32)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "person.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                }
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)

                Text(user.displayName)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(1)
                if let level = user.levelText {
                    Text(level)
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.primary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, LKSSpacing.md)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("提及 @\(user.displayName)")
        .accessibilityIdentifier("comment-composer-mention-user-\(user.uid)")
    }

    private var loadMoreRow: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
            if let message = model.loadMoreErrorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(message)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, LKSSpacing.md)
            }
            Button {
                Task { await model.loadMore(api: api, cache: cache) }
            } label: {
                HStack(spacing: LKSSpacing.sm) {
                    if model.isLoadingMore {
                        ProgressView()
                    }
                    Text(model.isLoadingMore ? "正在加载…" : "加载更多")
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                }
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.isLoadingMore)
            .padding(.horizontal, LKSSpacing.md)
            .accessibilityIdentifier("comment-composer-mention-load-more")
        }
    }
}
