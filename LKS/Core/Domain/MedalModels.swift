import Foundation

struct MedalBadge: Hashable, Sendable, Codable {
    let name: String
    let imageURL: URL?

    init(name: String, imageURL: URL? = nil) {
        self.name = name
        self.imageURL = imageURL
    }
}

struct Medal: Identifiable, Hashable, Sendable {
    var id: String
    let name: String
    let imageURL: URL?
    let equipped: Bool
    let canEquip: Bool
    let owned: Bool
    let canClaim: Bool
    let canExchange: Bool
    let statusText: String?
    let price: Int?
    let conditionText: String?
    let validityText: String?
    let groupKey: String?
    let groupTitle: String?
    let goodsID: String?

    init(
        id: String,
        name: String,
        imageURL: URL? = nil,
        equipped: Bool = false,
        canEquip: Bool = false,
        owned: Bool = false,
        canClaim: Bool = false,
        canExchange: Bool = false,
        statusText: String? = nil,
        price: Int? = nil,
        conditionText: String? = nil,
        validityText: String? = nil,
        groupKey: String? = nil,
        groupTitle: String? = nil,
        goodsID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.imageURL = imageURL
        self.equipped = equipped
        self.canEquip = canEquip
        self.owned = owned
        self.canClaim = canClaim
        self.canExchange = canExchange
        self.statusText = statusText
        self.price = price
        self.conditionText = conditionText
        self.validityText = validityText
        self.groupKey = groupKey
        self.groupTitle = groupTitle
        self.goodsID = goodsID
    }

    func withEquipped(_ value: Bool) -> Medal {
        Medal(
            id: id,
            name: name,
            imageURL: imageURL,
            equipped: value,
            canEquip: canEquip,
            owned: owned || value,
            canClaim: canClaim,
            canExchange: canExchange,
            statusText: statusText,
            price: price,
            conditionText: conditionText,
            validityText: validityText,
            groupKey: groupKey,
            groupTitle: groupTitle,
            goodsID: goodsID
        )
    }
}

struct MedalGroup: Identifiable, Hashable, Sendable {
    var id: String
    let title: String
    let description: String
    let medals: [Medal]

    init(id: String, title: String, description: String = "", medals: [Medal] = []) {
        self.id = id
        self.title = title
        self.description = description
        self.medals = medals
    }
}

struct MedalCenter: Hashable, Sendable {
    static let defaultEquippedLimit = 5

    let equippedLimit: Int
    let equippedCount: Int
    let equippedMedals: [Medal]
    let taskGroups: [MedalGroup]
    let shopMedals: [Medal]
    let shopPage: Int
    let shopPageSize: Int
    let shopTotal: Int?
    let ownedMedals: [Medal]
    let coinBalance: Int?

    init(
        equippedLimit: Int = MedalCenter.defaultEquippedLimit,
        equippedCount: Int = 0,
        equippedMedals: [Medal] = [],
        taskGroups: [MedalGroup] = [],
        shopMedals: [Medal] = [],
        shopPage: Int = 1,
        shopPageSize: Int = 24,
        shopTotal: Int? = nil,
        ownedMedals: [Medal] = [],
        coinBalance: Int? = nil
    ) {
        self.equippedLimit = equippedLimit
        self.equippedCount = equippedCount
        self.equippedMedals = equippedMedals
        self.taskGroups = taskGroups
        self.shopMedals = shopMedals
        self.shopPage = shopPage
        self.shopPageSize = shopPageSize
        self.shopTotal = shopTotal
        self.ownedMedals = ownedMedals
        self.coinBalance = coinBalance
    }

    var canEquipMore: Bool {
        equippedCount < equippedLimit
    }

    var hasMoreShop: Bool {
        guard let shopTotal, shopPageSize > 0 else {
            return shopMedals.count >= shopPageSize
        }
        return shopPage * shopPageSize < shopTotal
    }

    var allTaskMedals: [Medal] {
        taskGroups.flatMap(\.medals)
    }

    func withOwnedMedals(_ medals: [Medal]) -> MedalCenter {
        MedalCenter(
            equippedLimit: equippedLimit,
            equippedCount: equippedCount,
            equippedMedals: equippedMedals,
            taskGroups: taskGroups,
            shopMedals: shopMedals,
            shopPage: shopPage,
            shopPageSize: shopPageSize,
            shopTotal: shopTotal,
            ownedMedals: medals,
            coinBalance: coinBalance
        )
    }
}

struct ProfileUpdateResult: Hashable, Sendable {
    let nickname: String?
    let signature: String?
    let avatarURL: URL?

    init(nickname: String? = nil, signature: String? = nil, avatarURL: URL? = nil) {
        self.nickname = nickname
        self.signature = signature
        self.avatarURL = avatarURL
    }
}
