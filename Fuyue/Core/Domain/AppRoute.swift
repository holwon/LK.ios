import Foundation

enum AppRoute: Hashable, Sendable {
    case bookDetail(bookID: Int)
    case rankList
    case search
    case cacheManagement
    case about
}
