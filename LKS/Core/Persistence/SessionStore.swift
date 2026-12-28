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
                coinBalance: stored.coinBalance
            )
        )
    }

    var isGuest: Bool {
        session == nil
    }

    func save(_ session: Session) throws {
        let stored = StoredSession(
            uid: session.uid,
            securityKey: session.securityKey,
            nickname: session.profile.nickname,
            avatarURL: session.profile.avatarURL,
            coinBalance: session.profile.coinBalance
        )
        let data = try JSONEncoder().encode(stored)
        try keychain.write(data, key: Self.storageKey)
        self.session = session
    }

    func clear() {
        keychain.delete(key: Self.storageKey)
        session = nil
    }

    func updateCoinBalance(_ balance: Int?, nickname: String? = nil, avatarURL: URL? = nil) throws {
        guard let current = session else {
            return
        }
        let updated = Session(
            uid: current.uid,
            securityKey: current.securityKey,
            profile: UserProfile(
                uid: current.uid,
                nickname: nickname ?? current.profile.nickname,
                avatarURL: avatarURL ?? current.profile.avatarURL,
                coinBalance: balance ?? current.profile.coinBalance
            )
        )
        try save(updated)
    }
}

extension SessionStore: SessionProviding {
    nonisolated func securityKey() async -> String? {
        await MainActor.run {
            session?.securityKey
        }
    }
}
