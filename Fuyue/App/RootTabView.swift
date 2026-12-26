import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            Tab("发现", systemImage: "sparkles") {
                NavigationStack {
                    DiscoverView()
                        .navigationDestination(for: BookRoute.self) { route in
                            BookDetailView(bookID: route.bookID)
                        }
                }
            }

            Tab("书架", systemImage: "books.vertical") {
                NavigationStack {
                    LibraryView()
                        .navigationDestination(for: BookRoute.self) { route in
                            BookDetailView(bookID: route.bookID)
                        }
                }
            }

            Tab("我的", systemImage: "person.crop.circle") {
                NavigationStack {
                    AccountView()
                        .navigationDestination(for: BookRoute.self) { route in
                            BookDetailView(bookID: route.bookID)
                        }
                }
            }
        }
    }
}
