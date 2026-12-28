import Foundation
import Observation

@MainActor
@Observable
final class SessionManager {
    enum State: Equatable {
        case guest
        case restoring
        case authenticated(Session)
    }

    private(set) var state: State
    private(set) var isLoggingIn = false
    private(set) var loginError: String?
    private(set) var notice: String?

    @ObservationIgnored private let api: any APIClient
    @ObservationIgnored private let sessionStore: SessionStore
    @ObservationIgnored private let libraryStore: LibraryStore
    @ObservationIgnored private let cacheCleaner: SessionCacheCleaner
    @ObservationIgnored private let communityCache: CommunityCache?
    @ObservationIgnored private let messageCache: MessageCache?

    init(
        api: any APIClient,
        sessionStore: SessionStore,
        libraryStore: LibraryStore,
        cacheCleaner: SessionCacheCleaner = .live,
        communityCache: CommunityCache? = nil,
        messageCache: MessageCache? = nil
    ) {
        self.api = api
        self.sessionStore = sessionStore
        self.libraryStore = libraryStore
        self.cacheCleaner = cacheCleaner
        self.communityCache = communityCache
        self.messageCache = messageCache
        state = sessionStore.session == nil ? .guest : .restoring
    }

    var session: Session? {
        guard case .authenticated(let session) = state else {
            return nil
        }
        return session
    }

    var isAuthenticated: Bool {
        session != nil
    }

    func restore() async {
        guard let stored = sessionStore.session else {
            state = .guest
            return
        }
        state = .restoring
        do {
            if let restored = try await api.restoreSession(securityKey: stored.securityKey) {
                try? sessionStore.save(restored)
                await libraryStore.useScope(String(restored.uid))
                state = .authenticated(restored)
            } else {
                await expire()
            }
        } catch APIError.unauthorized {
            await expire()
        } catch {
            state = .authenticated(stored)
            notice = "网络连接失败，已使用离线会话"
        }
    }

    func login(username: String, password: String) async {
        guard case .guest = state, !isLoggingIn else {
            return
        }
        isLoggingIn = true
        loginError = nil
        do {
            let session = try await api.login(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            do {
                try sessionStore.save(session)
            } catch {
                loginError = "无法保存登录状态，请稍后重试"
                isLoggingIn = false
                return
            }
            await migrateGuestLibrary(to: session.uid)
            await communityCache?.clear()
            await messageCache?.clear()
            state = .authenticated(session)
            notice = nil
        } catch {
            loginError = Self.loginMessage(for: error)
        }
        isLoggingIn = false
    }

    func logout() async {
        let current = sessionStore.session
        if let key = current?.securityKey {
            try? await api.logout(securityKey: key)
        }
        sessionStore.clear()
        await libraryStore.useScope("guest")
        if let uid = current?.uid {
            cacheCleaner.clear(uid: uid)
        }
        await communityCache?.clear()
        await messageCache?.clear()
        state = .guest
        loginError = nil
        notice = nil
    }

    func handleSessionExpired() async {
        guard sessionStore.session != nil else {
            return
        }
        await expire()
    }

    func clearLoginError() {
        loginError = nil
    }

    func apply(session: Session) {
        try? sessionStore.save(session)
        state = .authenticated(session)
    }

    func updateProfile(_ profile: UserProfile) {
        guard case .authenticated(let current) = state else {
            return
        }
        apply(session: Session(uid: current.uid, securityKey: current.securityKey, profile: profile))
    }

    func updateCoinBalance(_ balance: Int?) {
        guard case .authenticated(let current) = state, let balance else {
            return
        }
        var profile = current.profile
        profile.coinBalance = balance
        updateProfile(profile)
    }

    func updateMedalBadges(_ badges: [MedalBadge]) {
        guard case .authenticated(let current) = state else {
            return
        }
        var profile = current.profile
        profile.medalBadges = badges
        updateProfile(profile)
    }

    func refreshProfile(api: any APIClient) async {
        guard case .authenticated = state else {
            return
        }
        do {
            let user = try await api.myProfile()
            guard case .authenticated(let latest) = state else {
                return
            }
            updateProfile(latest.profile.merging(user))
        } catch {
            // 保留现有会话资料，下次进入或刷新时重试
        }
    }

    static func loginMessage(for error: Error) -> String {
        guard let apiError = error as? APIError else {
            return "登录失败，请稍后重试"
        }
        switch apiError {
        case .business(2, _):
            return "密码错误，请重新输入"
        case .business(1001, _):
            return "用户不存在"
        case .business(8, _), .unauthorized:
            return "访问被拒绝，请重新登录"
        case .business(_, let message) where !message.isEmpty:
            return message
        default:
            return apiError.userMessage
        }
    }

    private func migrateGuestLibrary(to uid: Int) async {
        let guestShelf = (try? await libraryStore.shelf()) ?? []
        let guestHistory = (try? await libraryStore.history()) ?? []
        await libraryStore.useScope(String(uid))
        if !guestShelf.isEmpty {
            try? await libraryStore.mergeShelf(guestShelf)
        }
        if !guestHistory.isEmpty {
            try? await libraryStore.mergeHistory(guestHistory)
        }
    }

    private func expire() async {
        let uid = sessionStore.session?.uid
        sessionStore.clear()
        await libraryStore.useScope("guest")
        if let uid {
            cacheCleaner.clear(uid: uid)
        }
        await communityCache?.clear()
        await messageCache?.clear()
        state = .guest
        notice = "登录已失效，请重新登录"
    }
}
