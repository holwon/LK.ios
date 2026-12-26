import XCTest
@testable import Fuyue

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

    private static let avatarURL = URL(string: "https://example.test/avatar.png")!
    private static let session = Session(
        uid: 42,
        securityKey: "key-42",
        profile: UserProfile(uid: 42, nickname: "小浮", avatarURL: avatarURL, coinBalance: 100)
    )
}
