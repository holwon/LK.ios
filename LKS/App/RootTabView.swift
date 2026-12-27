import SwiftUI

struct RootTabView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("发现", systemImage: "sparkles") {
                AppRouteStack(environment: environment) {
                    DiscoverView()
                }
            }

            Tab("书架", systemImage: "books.vertical") {
                AppRouteStack(environment: environment) {
                    LibraryView()
                }
            }

            Tab("我的", systemImage: "person.crop.circle") {
                AppRouteStack(environment: environment) {
                    AccountView()
                }
            }
            .badge(myTabBadge)
        }
        .task {
            await refreshMessageUnread()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                return
            }
            Task {
                await refreshMessageUnread()
            }
        }
        .onChange(of: sessionManager.state) { _, state in
            switch state {
            case .authenticated:
                Task {
                    await environment.messageStore.refresh(
                        api: environment.api,
                        isLoggedIn: true
                    )
                }
            case .guest:
                Task {
                    await environment.messageStore.signOut()
                }
                environment.dynamicUnreadStore.reset()
            case .restoring:
                break
            }
        }
    }

    private var myTabBadge: Int {
        guard sessionManager.isAuthenticated else {
            return 0
        }
        return environment.messageStore.totalUnread
    }

    private func refreshMessageUnread() async {
        await environment.messageStore.refresh(
            api: environment.api,
            isLoggedIn: sessionManager.isAuthenticated
        )
    }
}

struct AppRouteStack<Content: View>: View {
    let environment: AppEnvironment
    @ViewBuilder let content: () -> Content
    @State private var router = AppRouter()

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.path) {
            content()
                .appRoutes(environment: environment)
        }
        .environment(router)
    }
}

extension View {
    func appRoutes(environment: AppEnvironment) -> some View {
        navigationDestination(for: AppRoute.self) { route in
            switch route {
            case .bookDetail(let bookID):
                BookDetailView(bookID: bookID)
            case .rankList:
                RankView()
            case .search:
                SearchView(historyStore: environment.searchHistoryStore)
            case .cacheManagement:
                CacheManagementView()
            case .about:
                AboutView()
            case .userProfile(let uid):
                UserProfileView(uid: uid)
            case .followList(let uid, let kind):
                FollowListView(uid: uid, kind: kind)
            case .dynamicFeed:
                DynamicFeedView()
            case .dynamicDetail(let dynamicID):
                DynamicDetailView(dynamicID: dynamicID)
            case .dynamicDetailComment(let dynamicID, let commentID):
                DynamicDetailView(dynamicID: dynamicID, focusCommentID: commentID)
            case .messageCenter:
                MessageCenterView()
            case .dmConversation(let peerUID, let peerName):
                DMConversationView(peerUID: peerUID, peerName: peerName)
            case .bookDetailComment(let bookID, let commentID):
                BookDetailView(bookID: bookID, focusCommentID: commentID)
            case .bookDetailRatingComment(let bookID, let commentID):
                BookDetailView(bookID: bookID, ratingFocusCommentID: commentID)
            case .reader(let target, let volumeCommentsVolumeID, let paragraphNo):
                ReaderView(
                    target: target,
                    initialVolumeCommentsVolumeID: volumeCommentsVolumeID,
                    initialParagraphNo: paragraphNo
                )
            case .coverViewer(let url, let title, let transitionID):
                CoverViewerDestinationView(url: url, title: title, transitionID: transitionID)
            }
        }
    }
}

private struct CoverViewerDestinationView: View {
    let url: URL?
    let title: String
    let transitionID: String
    @Environment(AppRouter.self) private var router
    @Namespace private var fallbackNamespace

    var body: some View {
        CoverViewerView(
            url: url,
            title: title,
            initialImage: router.coverInitialImage,
            transitionID: transitionID,
            transitionNamespace: router.coverTransitionNamespace ?? fallbackNamespace
        )
        .onDisappear {
            router.coverInitialImage = nil
        }
    }
}
