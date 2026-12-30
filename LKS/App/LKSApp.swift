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
        let sessionManager = SessionManager(
            api: environment.api,
            sessionStore: environment.sessionStore,
            libraryStore: environment.libraryStore,
            communityCache: environment.communityCache,
            messageCache: environment.messageStore.cache
        )
        if let seededSession = environment.uiTestSeededSession {
            sessionManager.apply(session: seededSession)
        }
        if !environment.isSignInFixtureMode, let client = environment.api as? BFFAPIClient {
            client.setUnauthorizedHandler { [weak sessionManager] in
                await sessionManager?.handleSessionExpired()
            }
        }
        _environment = State(initialValue: environment)
        _sessionManager = State(initialValue: sessionManager)
    }

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-reader-geometry-prototype") {
                ReaderGeometryPrototypeRootView()
            } else if ProcessInfo.processInfo.arguments.contains("-reader-prototype") {
                ReaderPrototypeRootView()
            } else {
                RootTabView()
                    .environment(environment)
                    .environment(sessionManager)
                    .task {
                        guard !environment.isSignInFixtureMode else {
                            return
                        }
                        await sessionManager.restore()
                    }
            }
        }
    }
}
