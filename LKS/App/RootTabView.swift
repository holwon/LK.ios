import SwiftUI

struct RootTabView: View {
    @Environment(AppEnvironment.self) private var environment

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
        }
    }
}

private extension View {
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
            }
        }
    }
}
