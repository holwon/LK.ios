import Foundation
import Observation

@MainActor
@Observable
final class SessionStore {
    private struct StoredSession: Codable {
        let uid: Int
        let securityKey: String
        let nickname: String
        let avatarURL: URL?
        let coinBalance: Int?
        let signature: String?
        let levelName: String?
        let level: Int?
        let exp: Int?
        let nextExp: Int?
        let isBrave: Bool?
        let medalBadges: [MedalBadge]?
    }

    private static let storageKey = "auth-session-v1"

    @ObservationIgnored private let keychain: any KeychainStoring
    private(set) var session: Session?

    init(keychain: any KeychainStoring = KeychainStore()) {
        self.keychain = keychain
        guard let data = keychain.read(key: Self.storageKey),
              let stored = try? JSONDecoder().decode(StoredSession.self, from: data)
        else {
            return
        }
        session = Session(
            uid: stored.uid,
            securityKey: stored.securityKey,
            profile: UserProfile(
                uid: stored.uid,
                nickname: stored.nickname,
                avatarURL: stored.avatarURL,
                coinBalance: stored.coinBalance,
                signature: stored.signature ?? "",
                levelName: stored.levelName,
                level: stored.level,
                exp: stored.exp,
                nextExp: stored.nextExp,
                isBrave: stored.isBrave ?? false,
                medalBadges: stored.medalBadges ?? []
            )
        )
    }

    var isGuest: Bool {
        session == nil
    }

    func save(_ session: Session) throws {
        let profile = session.profile
        let stored = StoredSession(
            uid: session.uid,
            securityKey: session.securityKey,
            nickname: profile.nickname,
            avatarURL: profile.avatarURL,
            coinBalance: profile.coinBalance,
            signature: profile.signature,
            levelName: profile.levelName,
            level: profile.level,
            exp: profile.exp,
            nextExp: profile.nextExp,
            isBrave: profile.isBrave,
            medalBadges: profile.medalBadges
        )
        let data = try JSONEncoder().encode(stored)
        try keychain.write(data, key: Self.storageKey)
        self.session = session
    }

    func clear() {
        keychain.delete(key: Self.storageKey)
        session = nil
    }
}

extension SessionStore: SessionProviding {
    nonisolated func securityKey() async -> String? {
        await MainActor.run {
            session?.securityKey
        }
    }
}
