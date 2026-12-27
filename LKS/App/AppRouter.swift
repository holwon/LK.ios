import SwiftUI
import UIKit

@MainActor
@Observable
final class AppRouter {
    var path: [AppRoute] = []
    var coverInitialImage: UIImage?
    var coverTransitionNamespace: Namespace.ID?

    func push(_ route: AppRoute) {
        path.append(route)
    }

    func pop() {
        if !path.isEmpty {
            path.removeLast()
        }
    }
}
