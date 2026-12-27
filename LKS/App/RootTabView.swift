import SwiftUI

struct RootTabView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("发现", systemImage: "sparkles") {
                NavigationStack {
                    DiscoverView()
                        .appRoutes(environment: environment)
                }
            }

            Tab("书架", systemImage: "books.vertical") {
                NavigationStack {
                    LibraryView()
                        .appRoutes(environment: environment)
                }
            }

            Tab("我的", systemImage: "person.crop.circle") {
                NavigationStack {
                    AccountView()
                        .appRoutes(environment: environment)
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
            case .reader(let target, let volumeCommentsVolumeID, let paragraphNo):
                ReaderView(
                    target: target,
                    initialVolumeCommentsVolumeID: volumeCommentsVolumeID,
                    initialParagraphNo: paragraphNo
                )
            }
        }
    }
}
