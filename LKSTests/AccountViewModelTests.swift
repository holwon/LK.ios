import XCTest
@testable import LKS

@MainActor
final class AccountViewModelTests: XCTestCase {
    func testGuestStateHasNoProfile() {
        let model = AccountViewModel()

        XCTAssertEqual(model.state, .guest)
        XCTAssertTrue(model.isGuest)
        XCTAssertNil(model.profile)
    }

    func testAuthenticatedSessionMapsProfile() {
        let model = AccountViewModel()

        model.apply(.authenticated(Self.session))

        XCTAssertEqual(
            model.state,
            .authenticated(
                AccountViewModel.Profile(
                    nickname: "小浮",
                    uid: 42,
                    avatarURL: Self.avatarURL,
                    coinBalance: 100
                )
            )
        )
        XCTAssertFalse(model.isGuest)
        XCTAssertEqual(model.displayName, "小浮")
        XCTAssertEqual(model.uidText, "UID 42")
        XCTAssertEqual(model.coinText, "100")
    }

    func testBlankNicknameAndMissingCoinsUseFallbacks() {
        let session = Session(
            uid: 7,
            securityKey: "key-7",
            profile: UserProfile(uid: 7, nickname: "  ", avatarURL: nil, coinBalance: nil)
        )
        let model = AccountViewModel()

        model.apply(.authenticated(session))

        XCTAssertEqual(model.displayName, "读者")
        XCTAssertEqual(model.coinText, "—")
    }

    func testRestoringStateKeepsProfileEmpty() {
        let model = AccountViewModel()

        model.apply(.restoring)

        XCTAssertEqual(model.state, .restoring)
        XCTAssertFalse(model.isGuest)
        XCTAssertNil(model.profile)
    }

    func testProfileMapsLevelProgressAndCoin() {
        let session = Session(
            uid: 1426391,
            securityKey: "key",
            profile: UserProfile(
                uid: 1426391,
                nickname: "ccvon",
                avatarURL: URL(string: "https://example.test/avatar.png"),
                coinBalance: 413,
                signature: "TA什么都没留下",
                levelName: "平民",
                level: 1,
                exp: 140,
                nextExp: 251
            )
        )
        let model = AccountViewModel()

        model.apply(.authenticated(session))

        XCTAssertEqual(model.coinText, "413")
        XCTAssertEqual(model.uidText, "UID 1426391")
        XCTAssertEqual(model.profile?.userGroupText, "平民")
        let level = model.profile?.accountLevel
        XCTAssertEqual(level?.exp, 140)
        XCTAssertEqual(level?.index, 0)
        XCTAssertEqual(level?.currentName, "平民")
        XCTAssertEqual(level?.nextLevelHint, "距骑士还差 111 积分")
        XCTAssertEqual(level?.progressFraction ?? 0, 140.0 / 251.0 / 8.0, accuracy: 0.0001)
    }

    func testAccountLevelThresholdsAndMaxLevel() {
        let knight = AccountLevel(exp: 251, nextExp: nil, name: nil)
        XCTAssertEqual(knight?.index, 1)
        XCTAssertEqual(knight?.currentName, "骑士")
        XCTAssertEqual(knight?.nextLevelHint, "距勋爵还差 750 积分")

        let emperor = AccountLevel(exp: 50001, nextExp: nil, name: nil)
        XCTAssertEqual(emperor?.index, 8)
        XCTAssertEqual(emperor?.currentName, "皇帝")
        XCTAssertNil(emperor?.nextLevelHint)
        XCTAssertEqual(emperor?.progressFraction, 1)

        XCTAssertNil(AccountLevel(exp: nil))
    }

    func testUserProfileMergingPublicUserAppliesProfileFields() {
        let current = UserProfile(
            uid: 42,
            nickname: "旧名",
            avatarURL: nil,
            coinBalance: 100,
            signature: "旧签名",
            levelName: "平民",
            level: 1,
            exp: 140,
            nextExp: 251
        )
        let user = PublicUser(
            uid: 42,
            nickname: "新名",
            avatarURL: URL(string: "https://example.test/new.png"),
            levelName: "骑士",
            level: 2,
            signature: "新签名",
            medalBadges: [MedalBadge(name: "签到达人", imageURL: URL(string: "https://example.test/m.png"))],
            coinBalance: 413,
            exp: 260,
            nextExp: 1001,
            isBrave: true
        )

        let merged = current.merging(user)

        XCTAssertEqual(merged.nickname, "新名")
        XCTAssertEqual(merged.avatarURL, user.avatarURL)
        XCTAssertEqual(merged.coinBalance, 413)
        XCTAssertEqual(merged.signature, "新签名")
        XCTAssertEqual(merged.levelName, "骑士")
        XCTAssertEqual(merged.level, 2)
        XCTAssertEqual(merged.exp, 260)
        XCTAssertEqual(merged.nextExp, 1001)
        XCTAssertTrue(merged.isBrave)
        XCTAssertEqual(merged.medalBadges, user.medalBadges)
    }

    private static let avatarURL = URL(string: "https://example.test/avatar.png")!
    private static let session = Session(
        uid: 42,
        securityKey: "key-42",
        profile: UserProfile(uid: 42, nickname: "小浮", avatarURL: avatarURL, coinBalance: 100)
    )
}
