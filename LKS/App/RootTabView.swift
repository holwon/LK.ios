import SwiftUI

struct RootTabView: View {
    private enum RootTab: Hashable {
        case discover
        case library
        case account
    }

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var signInToast: String?
    @State private var selectedTab: RootTab = .discover

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                tabView.tabViewStyle(.sidebarAdaptable)
            } else {
                tabView
            }
        }
        .task {
            if environment.opensSignInWelfareDirectly {
                selectedTab = .account
            }
            await refreshMessageUnread()
            await runDailySignInIfNeeded()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, !environment.isSignInFixtureMode else {
                return
            }
            Task {
                await refreshMessageUnread()
                await runDailySignInIfNeeded()
            }
        }
        .onChange(of: sessionManager.state) { _, state in
            switch state {
            case .authenticated(let session):
                environment.dailySignInCoordinator.prepareForAccount(uid: session.uid)
                Task {
                    await environment.messageStore.refresh(
                        api: environment.api,
                        isLoggedIn: true
                    )
                    await runDailySignInIfNeeded()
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
        .overlay(alignment: .bottom) {
            if let signInToast {
                LKSToast(message: signInToast)
                    .accessibilityIdentifier("sign-in-auto-toast")
                    .task(id: signInToast) {
                        try? await Task.sleep(for: .seconds(2))
                        guard !Task.isCancelled else {
                            return
                        }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            self.signInToast = nil
                        }
                    }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: signInToast)
    }

    private func runDailySignInIfNeeded() async {
        guard !environment.isSignInFixtureMode else {
            return
        }
        guard let uid = sessionManager.session?.uid else {
            return
        }
        let outcome = await environment.dailySignInCoordinator.checkAndSignIn(
            api: environment.signInAPI,
            uid: uid
        )
        if let balance = environment.dailySignInCoordinator.takeLatestCoinBalance() {
            sessionManager.updateCoinBalance(balance)
        }
        switch outcome {
        case .claimed(let rewardAmount, _):
            let message = rewardAmount > 0
                ? "签到成功，获得 \(rewardAmount) 轻币"
                : "签到成功"
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                signInToast = message
            }
        case .alreadySigned, .alreadySignedLocally, .notClaimable, .failed:
            break
        }
    }

    private var tabView: some View {
        TabView(selection: $selectedTab) {
            Tab("发现", systemImage: "sparkles", value: RootTab.discover) {
                AppRouteStack(environment: environment) {
                    DiscoverView()
                }
            }

            Tab("书架", systemImage: "books.vertical", value: RootTab.library) {
                AppRouteStack(environment: environment) {
                    LibraryView()
                }
            }

            Tab("我的", systemImage: "person.crop.circle", value: RootTab.account) {
                AppRouteStack(environment: environment) {
                    AccountView()
                }
            }
            .badge(myTabBadge)
        }
    }

    private var myTabBadge: Int {
        guard sessionManager.isAuthenticated else {
            return 0
        }
        return environment.messageStore.totalUnread
    }

    private func refreshMessageUnread() async {
        guard !environment.isSignInFixtureMode else {
            return
        }
        await environment.messageStore.refresh(
            api: environment.api,
            isLoggedIn: sessionManager.isAuthenticated
        )
    }
}

struct AppRouteStack<Content: View>: View {
    let environment: AppEnvironment
    @ViewBuilder let content: () -> Content
    @State private var router: AppRouter

    init(environment: AppEnvironment, @ViewBuilder content: @escaping () -> Content) {
        self.environment = environment
        self.content = content
        let router = AppRouter()
        if environment.opensSignInWelfareDirectly {
            router.path = [.signInWelfare]
        }
        _router = State(initialValue: router)
    }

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
            case .signInWelfare:
                SignInWelfareView()
            case .readingStats:
                ReadingStatsView()
            case .annotations(let bookID, let bookTitle):
                AnnotationsView(bookID: bookID, bookTitle: bookTitle)
            case .shareCard(let content):
                ShareCardPreviewView(content: content, imageCache: environment.imageCache)
            case .medalCenter:
                MedalCenterView()
            case .profileEdit:
                ProfileEditView()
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
