import SwiftUI

@main
@MainActor
struct LKSApp: App {
    @State private var environment: AppEnvironment
    @State private var sessionManager: SessionManager

    init() {
        let environment = ProcessInfo.processInfo.arguments.contains("-ui-testing")
            ? AppEnvironment.uiTesting()
            : AppEnvironment.live()
        _environment = State(initialValue: environment)
        _sessionManager = State(initialValue: SessionManager(
            api: environment.api,
            sessionStore: environment.sessionStore,
            libraryStore: environment.libraryStore,
            communityCache: environment.communityCache,
            messageCache: environment.messageStore.cache
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(environment)
                .environment(sessionManager)
                .task {
                    await sessionManager.restore()
                }
        }
    }
}
