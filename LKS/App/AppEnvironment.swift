import Foundation
import Observation

@MainActor
@Observable
final class AppEnvironment {
    let api: any APIClient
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
        annotationStore: AnnotationStore? = nil
    ) {
        self.api = api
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
        let sessionStore = SessionStore(keychain: PreviewKeychainStore())
        return make(sessionStore: sessionStore, scope: "ui-testing-\(UUID().uuidString)")
    }

    private static func make(sessionStore: SessionStore, scope: String) -> AppEnvironment {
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
            readingActivityStore: ReadingActivityStore(scope: scope),
            annotationStore: AnnotationStore(scope: scope)
        )
    }
}
