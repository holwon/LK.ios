import Foundation
import Observation

@MainActor
@Observable
final class AccountViewModel {
    struct Profile: Equatable {
        let nickname: String
        let uid: Int
        let avatarURL: URL?
        let coinBalance: Int?
    }

    enum State: Equatable {
        case guest
        case restoring
        case authenticated(Profile)
    }

    private(set) var state: State

    init(state: State = .guest) {
        self.state = state
    }

    var profile: Profile? {
        guard case .authenticated(let profile) = state else {
            return nil
        }
        return profile
    }

    var isGuest: Bool {
        state == .guest
    }

    var displayName: String {
        profile?.nickname ?? "读者"
    }

    var uidText: String {
        profile.map { "UID \($0.uid)" } ?? ""
    }

    var coinText: String {
        profile?.coinBalance.map(String.init) ?? "—"
    }

    func apply(_ state: SessionManager.State) {
        switch state {
        case .guest:
            self.state = .guest
        case .restoring:
            self.state = .restoring
        case .authenticated(let session):
            let nickname = session.profile.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
            self.state = .authenticated(
                Profile(
                    nickname: nickname.isEmpty ? "读者" : nickname,
                    uid: session.uid,
                    avatarURL: session.profile.avatarURL,
                    coinBalance: session.profile.coinBalance
                )
            )
        }
    }
}
