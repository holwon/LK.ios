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
        var levelName: String? = nil
        var level: Int? = nil
        var exp: Int? = nil
        var nextExp: Int? = nil
        var isBrave: Bool = false

        var accountLevel: AccountLevel? {
            AccountLevel(exp: exp, nextExp: nextExp, name: levelName)
        }

        var userGroupText: String? {
            if let levelName, !levelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return levelName
            }
            return accountLevel?.currentName
        }

        var uidText: String {
            "UID \(uid)"
        }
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
        profile?.uidText ?? ""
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
            let profile = session.profile
            self.state = .authenticated(
                Profile(
                    nickname: nickname.isEmpty ? "读者" : nickname,
                    uid: session.uid,
                    avatarURL: profile.avatarURL,
                    coinBalance: profile.coinBalance,
                    levelName: profile.levelName,
                    level: profile.level,
                    exp: profile.exp,
                    nextExp: profile.nextExp,
                    isBrave: profile.isBrave
                )
            )
        }
    }
}
