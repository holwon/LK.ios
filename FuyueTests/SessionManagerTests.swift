import XCTest
@testable import Fuyue

@MainActor
final class SessionManagerTests: XCTestCase {
    func testGuestStaysGuestWithoutRestoreCall() async {
        let api = FakeAPIClient()
        let manager = makeManager(api: api)

        XCTAssertEqual(manager.state, .guest)

        await manager.restore()

        XCTAssertEqual(manager.state, .guest)
        XCTAssertTrue(api.restoreSessionKeys.isEmpty)
    }

    func testLoginSuccessSavesSessionToKeychain() async throws {
        let api = FakeAPIClient()
        api.loginSession = Self.session
        let keychain = InMemoryKeychainStore()
        let manager = makeManager(api: api, keychain: keychain)

        await manager.login(username: "alice", password: "secret")

        XCTAssertEqual(manager.state, .authenticated(Self.session))
        XCTAssertEqual(manager.session?.uid, 42)
        XCTAssertEqual(api.loginCalls, [FakeAPIClient.LoginCall(username: "alice", password: "secret")])
        XCTAssertTrue(keychain.contains(key: "auth-session-v1"))
        XCTAssertNil(UserDefaults.standard.object(forKey: "auth-session-v1"))
    }

    func testRestoreUsesStoredKeyAndUpdatesProfile() async throws {
        let keychain = InMemoryKeychainStore()
        try SessionStore(keychain: keychain).save(Self.session)

        let updated = Session(
            uid: 42,
            securityKey: "key-42",
            profile: UserProfile(uid: 42, nickname: "新昵称", avatarURL: nil, coinBalance: 120)
        )
        let api = FakeAPIClient()
        api.restoreSessionValue = updated
        let sessionStore = SessionStore(keychain: keychain)
        let manager = SessionManager(api: api, sessionStore: sessionStore, libraryStore: makeLibraryStore())

        XCTAssertEqual(manager.state, .restoring)

        await manager.restore()

        XCTAssertEqual(manager.state, .authenticated(updated))
        XCTAssertEqual(api.restoreSessionKeys, ["key-42"])
        XCTAssertEqual(sessionStore.session?.profile.nickname, "新昵称")
    }

    func testInvalidRestoreClearsSessionAndShowsNotice() async throws {
        let keychain = InMemoryKeychainStore()
        try SessionStore(keychain: keychain).save(Self.session)

        let api = FakeAPIClient()
        api.restoreSessionValue = nil
        let manager = makeManager(api: api, keychain: keychain)

        await manager.restore()

        XCTAssertEqual(manager.state, .guest)
        XCTAssertNil(manager.session)
        XCTAssertFalse(keychain.contains(key: "auth-session-v1"))
        XCTAssertEqual(manager.notice, "登录已失效，请重新登录")
    }

    func testUnauthorizedRestoreClearsSession() async throws {
        let keychain = InMemoryKeychainStore()
        try SessionStore(keychain: keychain).save(Self.session)

        let api = FakeAPIClient()
        api.restoreSessionError = APIError.unauthorized
        let manager = makeManager(api: api, keychain: keychain)

        await manager.restore()

        XCTAssertEqual(manager.state, .guest)
        XCTAssertFalse(keychain.contains(key: "auth-session-v1"))
        XCTAssertEqual(manager.notice, "登录已失效，请重新登录")
    }

    func testNetworkFailureDuringRestoreKeepsOfflineSession() async throws {
        let keychain = InMemoryKeychainStore()
        try SessionStore(keychain: keychain).save(Self.session)

        let api = FakeAPIClient()
        api.restoreSessionError = APIError.network("offline")
        let manager = makeManager(api: api, keychain: keychain)

        await manager.restore()

        XCTAssertEqual(manager.state, .authenticated(Self.session))
        XCTAssertEqual(manager.notice, "网络连接失败，已使用离线会话")
    }

    func testLogoutCallsAPIAndClearsKeychainAndUIDCache() async throws {
        let keychain = InMemoryKeychainStore()
        try SessionStore(keychain: keychain).save(Self.session)

        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let applicationSupport = root.appendingPathComponent("ApplicationSupport", isDirectory: true)
        let caches = root.appendingPathComponent("Caches", isDirectory: true)
        let uidDirectory = applicationSupport.appendingPathComponent("Fuyue/42", isDirectory: true)
        let uidCache = caches.appendingPathComponent("Fuyue/42", isDirectory: true)
        try FileManager.default.createDirectory(at: uidDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: uidCache, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: root)
        }

        let api = FakeAPIClient()
        api.restoreSessionValue = Self.session
        let manager = SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: keychain),
            libraryStore: makeLibraryStore(),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: applicationSupport, cachesBase: caches)
        )
        await manager.restore()

        await manager.logout()

        XCTAssertEqual(api.logoutKeys, ["key-42"])
        XCTAssertEqual(manager.state, .guest)
        XCTAssertFalse(keychain.contains(key: "auth-session-v1"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: uidDirectory.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: uidCache.path))
    }

    func testLoginKeepsGuestLibraryRecords() async throws {
        let store = makeLibraryStore()
        try await store.saveShelf([
            ShelfRecord(
                bookID: 7,
                title: "游客收藏",
                authorName: "作者",
                coverURL: nil,
                addedAt: Date(timeIntervalSince1970: 100),
                lastReadAt: nil,
                progressPercent: 0,
                isFinished: false,
                isCached: false
            )
        ])
        let api = FakeAPIClient()
        api.loginSession = Self.session
        let manager = makeManager(api: api, libraryStore: store)

        await manager.login(username: "alice", password: "secret")

        let shelf = try await store.shelf()
        XCTAssertEqual(shelf.map(\.bookID), [7])
    }

    func testExpiredSessionReturnsToGuestWithNotice() async {
        let api = FakeAPIClient()
        api.loginSession = Self.session
        let manager = makeManager(api: api)
        await manager.login(username: "alice", password: "secret")

        await manager.handleSessionExpired()

        XCTAssertEqual(manager.state, .guest)
        XCTAssertEqual(manager.notice, "登录已失效，请重新登录")
    }

    func testLoginErrorMessages() async {
        let cases: [(any Error, String)] = [
            (APIError.business(code: 2, message: ""), "密码错误，请重新输入"),
            (APIError.business(code: 1001, message: ""), "用户不存在"),
            (APIError.business(code: 8, message: ""), "访问被拒绝，请重新登录"),
            (APIError.unauthorized, "访问被拒绝，请重新登录"),
            (APIError.timeout, "请求超时，请稍后重试")
        ]

        for (error, expected) in cases {
            let api = FakeAPIClient()
            api.loginError = error
            let manager = makeManager(api: api)

            await manager.login(username: "alice", password: "wrong")

            XCTAssertEqual(manager.loginError, expected)
            XCTAssertEqual(manager.state, .guest)
        }
    }

    private func makeManager(
        api: FakeAPIClient,
        keychain: InMemoryKeychainStore = InMemoryKeychainStore(),
        libraryStore: LibraryStore? = nil
    ) -> SessionManager {
        SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: keychain),
            libraryStore: libraryStore ?? makeLibraryStore(),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil)
        )
    }

    private func makeLibraryStore() -> LibraryStore {
        LibraryStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true))
    }

    private static let session = Session(
        uid: 42,
        securityKey: "key-42",
        profile: UserProfile(uid: 42, nickname: "小浮", avatarURL: nil, coinBalance: 100)
    )
}
