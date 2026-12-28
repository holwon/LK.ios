import Foundation
import Testing
@testable import LKS

struct MedalAndProfileTests {
    @Test func profileValidationChecksNicknameAndSignature() {
        #expect(ProfileEditValidator.validate(nickname: "一名读者", signature: "") == nil)
        #expect(ProfileEditValidator.validate(nickname: "一", signature: "")?.contains("2") == true)
        #expect(ProfileEditValidator.validate(nickname: String(repeating: "名", count: 17), signature: "")?.contains("16") == true)
        #expect(ProfileEditValidator.validate(nickname: "正常昵称", signature: String(repeating: "签", count: 49))?.contains("48") == true)
    }

    @Test func profileErrorCodesMapToMessages() {
        #expect(ProfileEditValidator.message(for: APIError.business(code: 1006, message: "")) == "昵称包含不允许的字符或已被占用")
        #expect(ProfileEditValidator.message(for: APIError.business(code: 1007, message: "")) == "签名内容不符合要求")
        #expect(ProfileEditValidator.message(for: APIError.business(code: 1009, message: "")) == "资料修改过于频繁，请稍后再试")
        #expect(ProfileEditValidator.message(for: APIError.business(code: 1234, message: "自定义")) == "自定义")
    }

    @Test func medalCenterPaginationAndEquipLimit() {
        let center = MedalCenter(
            equippedLimit: 5,
            equippedCount: 2,
            shopMedals: Array(repeating: Medal(id: "s", name: "勋章"), count: 24),
            shopPage: 1,
            shopPageSize: 24,
            shopTotal: 60
        )
        #expect(center.canEquipMore)
        #expect(center.hasMoreShop)
        let full = MedalCenter(equippedLimit: 5, equippedCount: 5)
        #expect(!full.canEquipMore)
    }

    @Test func medalBadgeStripFallbackUsesTextWhenImageMissing() {
        let badge = MedalBadge(name: "荣誉读者")
        #expect(badge.imageURL == nil)
        #expect(badge.name == "荣誉读者")
    }
}
