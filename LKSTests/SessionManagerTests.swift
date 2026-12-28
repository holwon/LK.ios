import XCTest
@testable import LKS

@MainActor
final class SessionManagerTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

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
        let uidDirectory = applicationSupport.appendingPathComponent("LKS/42", isDirectory: true)
        let uidCache = caches.appendingPathComponent("LKS/42", isDirectory: true)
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

    func testLogoutClearsCommunityCache() async throws {
        let cache = CommunityCache()
        try await seedCommunityCache(cache)
        let keychain = InMemoryKeychainStore()
        try SessionStore(keychain: keychain).save(Self.session)
        let api = FakeAPIClient()
        api.restoreSessionValue = Self.session
        let manager = SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: keychain),
            libraryStore: makeLibraryStore(),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil),
            communityCache: cache
        )
        await manager.restore()

        await manager.logout()

        let cachedPage = await cache.commentPage(for: Self.cacheQuery)
        let cachedEmojis = await cache.emojiCatalog()
        XCTAssertNil(cachedPage)
        XCTAssertNil(cachedEmojis)
    }

    func testLoginClearsCommunityCache() async throws {
        let cache = CommunityCache()
        try await seedCommunityCache(cache)
        let api = FakeAPIClient()
        api.loginSession = Self.session
        let manager = SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: InMemoryKeychainStore()),
            libraryStore: makeLibraryStore(),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil),
            communityCache: cache
        )

        await manager.login(username: "alice", password: "secret")

        let cachedPage = await cache.commentPage(for: Self.cacheQuery)
        let cachedEmojis = await cache.emojiCatalog()
        XCTAssertNil(cachedPage)
        XCTAssertNil(cachedEmojis)
    }

    func testSessionExpiryClearsCommunityCache() async throws {
        let cache = CommunityCache()
        let api = FakeAPIClient()
        api.loginSession = Self.session
        let manager = SessionManager(
            api: api,
            sessionStore: SessionStore(keychain: InMemoryKeychainStore()),
            libraryStore: makeLibraryStore(),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil),
            communityCache: cache
        )
        await manager.login(username: "alice", password: "secret")
        try await seedCommunityCache(cache)

        await manager.handleSessionExpired()

        let cachedPage = await cache.commentPage(for: Self.cacheQuery)
        let cachedEmojis = await cache.emojiCatalog()
        XCTAssertNil(cachedPage)
        XCTAssertNil(cachedEmojis)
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

    func testCode8ResponseFromReadEndpointExpiresActiveSessionThroughClientHandler() async {
        let keychain = InMemoryKeychainStore()
        try? SessionStore(keychain: keychain).save(Self.session)
        let sessionStore = SessionStore(keychain: keychain)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let client = BFFAPIClient(
            baseURL: URL(string: "https://example.test")!,
            session: URLSession(configuration: config),
            sessionProvider: sessionStore
        )
        let manager = SessionManager(
            api: client,
            sessionStore: sessionStore,
            libraryStore: makeLibraryStore(),
            cacheCleaner: SessionCacheCleaner(applicationSupportBase: nil, cachesBase: nil)
        )
        let counter = UnauthorizedHandlerCounter()
        client.setUnauthorizedHandler { [weak manager] in
            await counter.increment()
            await manager?.handleSessionExpired()
        }
        MockURLProtocol.handler = { _ in
            let body = Data("{\"code\":8,\"message\":\"请登录\"}".utf8)
            let response = HTTPURLResponse(
                url: URL(string: "https://example.test")!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, body)
        }

        do {
            _ = try await client.homeFeed(channel: .hot, page: 1, pageSize: 20)
            XCTFail("code 8 应抛出 unauthorized")
        } catch APIError.unauthorized {
        } catch {
            XCTFail("错误类型不正确：\(error)")
        }

        let handlerCount = await counter.value
        XCTAssertEqual(handlerCount, 1, "集中处理应只触发一次")
        XCTAssertEqual(manager.state, .guest)
        XCTAssertNil(sessionStore.session)
        XCTAssertEqual(manager.notice, "登录已失效，请重新登录")
    }

    func testSessionStorePersistsExtendedProfileFields() throws {
        let keychain = InMemoryKeychainStore()
        let store = SessionStore(keychain: keychain)
        let badge = MedalBadge(name: "签到达人", imageURL: URL(string: "https://example.test/m.png"))
        let session = Session(
            uid: 1426391,
            securityKey: "key",
            profile: UserProfile(
                uid: 1426391,
                nickname: "ccvon",
                avatarURL: URL(string: "https://example.test/a.png"),
                coinBalance: 413,
                signature: "TA什么都没留下",
                levelName: "平民",
                level: 1,
                exp: 140,
                nextExp: 251,
                isBrave: true,
                medalBadges: [badge]
            )
        )

        try store.save(session)

        let reloaded = SessionStore(keychain: keychain)
        XCTAssertEqual(reloaded.session, session)
    }

    func testRefreshProfileUpdatesSessionFromMyProfile() async throws {
        let api = FakeAPIClient()
        api.loginSession = Session(
            uid: 42,
            securityKey: "key-42",
            profile: UserProfile(uid: 42, nickname: "旧名", coinBalance: 100)
        )
        let sessionStore = SessionStore(keychain: InMemoryKeychainStore())
        let manager = SessionManager(api: api, sessionStore: sessionStore, libraryStore: makeLibraryStore())
        await manager.login(username: "alice", password: "secret")

        api.myProfileResponses = [.success(PublicUser(
            uid: 42,
            nickname: "新名",
            avatarURL: URL(string: "https://example.test/a.png"),
            levelName: "骑士",
            level: 2,
            signature: "签名",
            medalBadges: [MedalBadge(name: "签到达人", imageURL: nil)],
            coinBalance: 413,
            exp: 260,
            nextExp: 1001
        ))]

        await manager.refreshProfile(api: api)

        let profile = try XCTUnwrap(manager.session?.profile)
        XCTAssertEqual(profile.nickname, "新名")
        XCTAssertEqual(profile.avatarURL?.absoluteString, "https://example.test/a.png")
        XCTAssertEqual(profile.coinBalance, 413)
        XCTAssertEqual(profile.signature, "签名")
        XCTAssertEqual(profile.levelName, "骑士")
        XCTAssertEqual(profile.level, 2)
        XCTAssertEqual(profile.exp, 260)
        XCTAssertEqual(profile.nextExp, 1001)
        XCTAssertEqual(profile.medalBadges.map(\.name), ["签到达人"])
        XCTAssertEqual(sessionStore.session?.profile.coinBalance, 413)
    }

    func testUpdateCoinBalancePreservesExtendedProfileFields() async throws {
        let api = FakeAPIClient()
        api.loginSession = Session(
            uid: 42,
            securityKey: "key-42",
            profile: UserProfile(
                uid: 42,
                nickname: "小浮",
                coinBalance: 100,
                signature: "签名",
                levelName: "平民",
                exp: 140,
                nextExp: 251,
                medalBadges: [MedalBadge(name: "签到达人", imageURL: nil)]
            )
        )
        let manager = makeManager(api: api)
        await manager.login(username: "alice", password: "secret")

        manager.updateCoinBalance(413)

        let profile = try XCTUnwrap(manager.session?.profile)
        XCTAssertEqual(profile.coinBalance, 413)
        XCTAssertEqual(profile.signature, "签名")
        XCTAssertEqual(profile.levelName, "平民")
        XCTAssertEqual(profile.exp, 140)
        XCTAssertEqual(profile.nextExp, 251)
        XCTAssertEqual(profile.medalBadges.map(\.name), ["签到达人"])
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

    private static let cacheQuery = CommentQuery(scope: .book, bookID: 1338, page: 1, pageSize: 20, sort: .hot)

    private func seedCommunityCache(_ cache: CommunityCache) async throws {
        let page = CommentPage(
            items: [
                Comment(
                    id: 1,
                    author: CommentAuthor(
                        uid: 1,
                        nickname: "读者",
                        avatarURL: nil,
                        levelName: nil,
                        level: nil,
                        medals: [],
                        followed: false,
                        canDM: false,
                        dmDisabledReason: nil
                    ),
                    content: "评论"
                )
            ],
            page: 1,
            hasMore: false
        )
        await cache.storeCommentPage(page, for: Self.cacheQuery)
        await cache.storeEmojiCatalog([
            CommentEmoji(id: 1, code: "[s:1]", url: URL(string: "https://static.example.test/1.gif")!)
        ])
    }
}

private actor UnauthorizedHandlerCounter {
    private(set) var value = 0

    func increment() {
        value += 1
    }
}
