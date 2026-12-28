import Foundation
import Observation

@MainActor
@Observable
final class AppEnvironment {
    let api: any APIClient
    let signInAPI: any SignInAPI
    let signInFixture: SignInFixture?
    let sessionStore: SessionStore
    let libraryStore: LibraryStore
    let progressStore: ProgressStore
    let bookmarkStore: BookmarkStore
    let settingsStore: ReaderSettingsStore
    let searchHistoryStore: SearchHistoryStore
    let chapterCache: ChapterCache
    let imageCache: ImageCache
    let communityCache: CommunityCache
    let dynamicUnreadStore: DynamicUnreadStore
    let messageStore: MessageUnreadStore
    let signInStateStore: SignInStateStore
    let dailySignInCoordinator: DailySignInCoordinator
    let readingActivityStore: ReadingActivityStore
    let annotationStore: AnnotationStore

    var session: Session? {
        sessionStore.session
    }

    var isGuest: Bool {
        session == nil
    }

    var isSignInFixtureMode: Bool {
        signInFixture != nil
    }

    var opensSignInWelfareDirectly: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-ui-testing") && arguments.contains("-ui-testing-open-signin")
    }

    var uiTestSeededSession: Session? {
        guard signInFixture != nil else {
            return nil
        }
        return Session(
            uid: 1426391,
            securityKey: "ui-test-fixture",
            profile: UserProfile(
                uid: 1426391,
                nickname: "ccvon",
                coinBalance: 413,
                signature: "读好书，看好故事",
                levelName: "平民",
                level: 1,
                exp: 140,
                nextExp: 251
            )
        )
    }

    init(
        api: any APIClient,
        sessionStore: SessionStore,
        libraryStore: LibraryStore,
        progressStore: ProgressStore,
        bookmarkStore: BookmarkStore,
        settingsStore: ReaderSettingsStore,
        searchHistoryStore: SearchHistoryStore,
        chapterCache: ChapterCache,
        imageCache: ImageCache,
        communityCache: CommunityCache,
        dynamicUnreadStore: DynamicUnreadStore,
        messageStore: MessageUnreadStore = MessageUnreadStore(),
        signInStateStore: SignInStateStore? = nil,
        readingActivityStore: ReadingActivityStore? = nil,
        annotationStore: AnnotationStore? = nil,
        signInAPI: (any SignInAPI)? = nil,
        signInFixture: SignInFixture? = nil
    ) {
        self.api = api
        self.signInAPI = signInAPI ?? (api as any SignInAPI)
        self.signInFixture = signInFixture
        self.sessionStore = sessionStore
        self.libraryStore = libraryStore
        self.progressStore = progressStore
        self.bookmarkStore = bookmarkStore
        self.settingsStore = settingsStore
        self.searchHistoryStore = searchHistoryStore
        self.chapterCache = chapterCache
        self.imageCache = imageCache
        self.communityCache = communityCache
        self.dynamicUnreadStore = dynamicUnreadStore
        self.messageStore = messageStore
        let resolvedSignInStore = signInStateStore ?? SignInStateStore(scope: "shared")
        self.signInStateStore = resolvedSignInStore
        self.dailySignInCoordinator = DailySignInCoordinator(stateStore: resolvedSignInStore)
        self.readingActivityStore = readingActivityStore ?? ReadingActivityStore(scope: "shared")
        self.annotationStore = annotationStore ?? AnnotationStore(scope: "shared")
    }

    static func live() -> AppEnvironment {
        let sessionStore = SessionStore()
        let scope = sessionStore.session.map { String($0.uid) } ?? "guest"
        return make(sessionStore: sessionStore, scope: scope)
    }

    static func uiTesting() -> AppEnvironment {
        #if DEBUG
        if let fixture = SignInFixture(arguments: ProcessInfo.processInfo.arguments) {
            let scope = "ui-testing-fixture-\(fixture.rawValue)-\(UUID().uuidString)"
            return make(
                sessionStore: SessionStore(keychain: PreviewKeychainStore()),
                scope: scope,
                signInFixture: fixture,
                signInAPI: SignInFixtureAPI(fixture: fixture),
                signInStateStore: SignInStateStore(scope: scope)
            )
        }
        #endif
        let scope = "ui-testing-\(UUID().uuidString)"
        let sessionStore = SessionStore(keychain: PreviewKeychainStore())
        return make(
            sessionStore: sessionStore,
            scope: scope,
            signInStateStore: SignInStateStore(scope: scope)
        )
    }

    private static func make(
        sessionStore: SessionStore,
        scope: String,
        signInFixture: SignInFixture? = nil,
        signInAPI: (any SignInAPI)? = nil,
        signInStateStore: SignInStateStore? = nil
    ) -> AppEnvironment {
        AppEnvironment(
            api: BFFAPIClient(sessionProvider: sessionStore),
            sessionStore: sessionStore,
            libraryStore: LibraryStore(scope: scope),
            progressStore: ProgressStore(scope: scope),
            bookmarkStore: BookmarkStore(scope: scope),
            settingsStore: ReaderSettingsStore(scope: scope),
            searchHistoryStore: SearchHistoryStore(scope: scope),
            chapterCache: ChapterCache(scope: scope),
            imageCache: ImageCache(scope: scope),
            communityCache: CommunityCache(),
            dynamicUnreadStore: DynamicUnreadStore(),
            messageStore: MessageUnreadStore(),
            signInStateStore: signInStateStore,
            readingActivityStore: ReadingActivityStore(scope: scope),
            annotationStore: AnnotationStore(scope: scope),
            signInAPI: signInAPI,
            signInFixture: signInFixture
        )
    }
}
