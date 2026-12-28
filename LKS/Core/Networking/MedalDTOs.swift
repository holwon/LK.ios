import Foundation

struct FlexibleMedalTagDTO: Decodable, Sendable {
    let name: String?
    let image: String?

    private enum CodingKeys: String, CodingKey {
        case name, tagName, label, title
        case image, img, icon, iconUrl, icon_url, imageUrl, image_url
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer() {
            if let value = try? container.decode(String.self) {
                name = value
                image = nil
                return
            }
            if let value = try? container.decode(Int.self) {
                name = String(value)
                image = nil
                return
            }
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        var resolvedName: String?
        resolvedName = try? container.decodeIfPresent(String.self, forKey: .name)
        if resolvedName == nil {
            resolvedName = try? container.decodeIfPresent(String.self, forKey: .tagName)
        }
        if resolvedName == nil {
            resolvedName = try? container.decodeIfPresent(String.self, forKey: .label)
        }
        if resolvedName == nil {
            resolvedName = try? container.decodeIfPresent(String.self, forKey: .title)
        }
        name = resolvedName
        var resolvedImage: String?
        resolvedImage = try? container.decodeIfPresent(String.self, forKey: .image)
        if resolvedImage == nil {
            resolvedImage = try? container.decodeIfPresent(String.self, forKey: .img)
        }
        if resolvedImage == nil {
            resolvedImage = try? container.decodeIfPresent(String.self, forKey: .icon)
        }
        if resolvedImage == nil {
            resolvedImage = try? container.decodeIfPresent(String.self, forKey: .iconUrl)
        }
        if resolvedImage == nil {
            resolvedImage = try? container.decodeIfPresent(String.self, forKey: .icon_url)
        }
        if resolvedImage == nil {
            resolvedImage = try? container.decodeIfPresent(String.self, forKey: .imageUrl)
        }
        if resolvedImage == nil {
            resolvedImage = try? container.decodeIfPresent(String.self, forKey: .image_url)
        }
        image = resolvedImage
    }
}

struct MedalItemDTO: Decodable, Sendable {
    let id: FlexibleInt?
    let medalId: FlexibleInt?
    let goodsId: FlexibleInt?
    let rawId: FlexibleInt?
    let name: FlexibleString?
    let title: FlexibleString?
    let image: String?
    let img: String?
    let icon: String?
    let iconUrl: String?
    let equipped: FlexibleBool?
    let equip: FlexibleBool?
    let isEquipped: FlexibleBool?
    let canEquip: FlexibleBool?
    let owned: FlexibleBool?
    let hasOwned: FlexibleBool?
    let obtained: FlexibleBool?
    let claimable: FlexibleBool?
    let canClaim: FlexibleBool?
    let canExchange: FlexibleBool?
    let statusText: FlexibleString?
    let stateText: FlexibleString?
    let coinPrice: FlexibleInt?
    let price: FlexibleInt?
    let cost: FlexibleInt?
    let coin: FlexibleInt?
    let description: FlexibleString?
    let conditionText: FlexibleString?
    let condition: FlexibleString?
    let requirement: FlexibleString?
    let validityText: FlexibleString?
    let groupKey: FlexibleString?
    let groupTitle: FlexibleString?

    var resolvedID: String? {
        let candidates = [id?.value, medalId?.value, goodsId?.value, rawId?.value]
            .compactMap { $0 }
        if let first = candidates.first(where: { $0 > 0 }) {
            return String(first)
        }
        return firstNonEmpty([name?.value, title?.value])
    }

    var resolvedGoodsID: String? {
        if let value = goodsId?.value, value > 0 {
            return String(value)
        }
        return resolvedID
    }

    var resolvedName: String? {
        firstNonEmpty([name?.value, title?.value])
    }

    var resolvedImageURL: String? {
        firstNonEmpty([image, img, icon, iconUrl])
    }

    var resolvedStatusText: String? {
        firstNonEmpty([statusText?.value, stateText?.value])
    }

    var resolvedConditionText: String? {
        firstNonEmpty([conditionText?.value, condition?.value, requirement?.value, description?.value])
    }

    var resolvedDescription: String? {
        firstNonEmpty([description?.value, conditionText?.value, requirement?.value])
    }

    var resolvedPrice: Int? {
        [coinPrice?.value, price?.value, cost?.value, coin?.value].compactMap { $0 }.first
    }

    var resolvedEquipped: Bool {
        equipped?.value ?? equip?.value ?? isEquipped?.value ?? false
    }

    var isOwned: Bool {
        if let explicit = owned?.value ?? hasOwned?.value ?? obtained?.value {
            return explicit
        }
        return resolvedStatusText == "已获得"
    }

    var isCanClaim: Bool {
        claimable?.value ?? canClaim?.value ?? false
    }

    var isCanExchange: Bool {
        canExchange?.value ?? false
    }

    var isCanEquip: Bool {
        canEquip?.value ?? (!resolvedEquipped && isOwned)
    }

    private func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}

struct MedalGroupDTO: Decodable, Sendable {
    let groupId: FlexibleInt?
    let group_id: FlexibleInt?
    let id: FlexibleInt?
    let title: FlexibleString?
    let name: FlexibleString?
    let description: FlexibleString?
    let desc: FlexibleString?
    let items: [MedalItemDTO]?
    let medals: [MedalItemDTO]?
    let list: [MedalItemDTO]?

    var resolvedID: String {
        let identifier = [groupId?.value, group_id?.value, id?.value].compactMap { $0 }.first(where: { $0 > 0 })
        if let identifier {
            return String(identifier)
        }
        return firstNonEmpty([title?.value, name?.value]) ?? "group"
    }

    var resolvedTitle: String {
        firstNonEmpty([title?.value, name?.value]) ?? "任务勋章"
    }

    var resolvedDescription: String {
        firstNonEmpty([description?.value, desc?.value]) ?? ""
    }

    var resolvedItems: [MedalItemDTO] {
        items ?? medals ?? list ?? []
    }

    private func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}

struct MedalShopDTO: Decodable, Sendable {
    let list: [MedalItemDTO]?
    let items: [MedalItemDTO]?
    let goods: [MedalItemDTO]?
    let pageInfo: PageInfoDTO?
    let pagination: PaginationDTO?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let array = try? container.decode([MedalItemDTO].self) {
            list = array
            items = nil
            goods = nil
            pageInfo = nil
            pagination = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        list = try? container.decodeIfPresent([MedalItemDTO].self, forKey: .list)
        items = try? container.decodeIfPresent([MedalItemDTO].self, forKey: .items)
        goods = try? container.decodeIfPresent([MedalItemDTO].self, forKey: .goods)
        pageInfo = try? container.decodeIfPresent(PageInfoDTO.self, forKey: .pageInfo)
        pagination = try? container.decodeIfPresent(PaginationDTO.self, forKey: .pagination)
    }

    private enum CodingKeys: String, CodingKey {
        case list, items, goods, pageInfo, pagination
    }

    var resolvedItems: [MedalItemDTO] {
        list ?? items ?? goods ?? []
    }
}

struct MedalOwnedDTO: Decodable, Sendable {
    let items: [MedalItemDTO]

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let array = try? container.decode([MedalItemDTO].self) {
            items = array
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let taskGroups = (try? container.decodeIfPresent([MedalGroupDTO].self, forKey: .taskMedals)) ?? []
        let exchange = try? container.decodeIfPresent(MedalShopDTO.self, forKey: .exchangeMedals)
        items = taskGroups.flatMap(\.resolvedItems) + (exchange?.resolvedItems ?? [])
    }

    private enum CodingKeys: String, CodingKey {
        case taskMedals, exchangeMedals
    }
}

struct MedalCenterDTO: Decodable, Sendable {
    let equippedLimit: FlexibleInt?
    let equippedCount: FlexibleInt?
    let equippedItems: [MedalItemDTO]?
    let equippedMedals: [MedalItemDTO]?
    let myMedals: MedalOwnedDTO?
    let taskMedals: [MedalGroupDTO]?
    let exchangeMedals: MedalShopDTO?
    let shop: MedalShopDTO?
    let goods: [MedalItemDTO]?
    let wallet: UserWalletDTO?

    var resolvedEquippedLimit: Int {
        equippedLimit?.value ?? MedalCenter.defaultEquippedLimit
    }

    var resolvedEquippedItems: [MedalItemDTO] {
        equippedItems ?? equippedMedals ?? []
    }

    var resolvedMyMedals: [MedalItemDTO] {
        myMedals?.items ?? resolvedEquippedItems
    }

    var resolvedTaskGroups: [MedalGroupDTO] {
        taskMedals ?? []
    }

    var resolvedShop: MedalShopDTO? {
        exchangeMedals ?? shop
    }
}

enum MedalMappers {
    static func url(_ string: String?) -> URL? {
        CommunityMappers.url(string)
    }

    static func medal(_ dto: MedalItemDTO, forceEquipped: Bool = false) -> Medal? {
        guard let id = dto.resolvedID else {
            return nil
        }
        let equipped = forceEquipped || dto.resolvedEquipped
        return Medal(
            id: id,
            name: dto.resolvedName ?? "",
            imageURL: url(dto.resolvedImageURL),
            equipped: equipped,
            canEquip: dto.isCanEquip,
            owned: dto.isOwned || equipped,
            canClaim: dto.isCanClaim,
            canExchange: dto.isCanExchange,
            statusText: dto.resolvedStatusText,
            price: dto.resolvedPrice,
            conditionText: dto.resolvedConditionText,
            validityText: dto.validityText?.value,
            groupKey: dto.groupKey?.value,
            groupTitle: dto.groupTitle?.value,
            goodsID: dto.resolvedGoodsID
        )
    }

    static func center(_ dto: MedalCenterDTO, requestedPage: Int) -> MedalCenter {
        let equipped = dto.resolvedEquippedItems.compactMap { medal($0, forceEquipped: true) }
        let groups = dto.resolvedTaskGroups.map { group in
            MedalGroup(
                id: group.resolvedID,
                title: group.resolvedTitle,
                description: group.resolvedDescription,
                medals: group.resolvedItems.compactMap { medal($0) }
            )
        }
        let shop = dto.resolvedShop
        let shopItems = (shop?.resolvedItems ?? dto.goods ?? []).compactMap { medal($0) }
        let pageSize = max(shop?.pageInfo?.size ?? shop?.pagination?.pageSize ?? 24, 1)
        let total = shop?.pageInfo?.count ?? shop?.pagination?.total
        let owned = (dto.myMedals?.items ?? []).compactMap { medal($0) }
        return MedalCenter(
            equippedLimit: dto.resolvedEquippedLimit,
            equippedCount: dto.equippedCount?.value ?? equipped.count,
            equippedMedals: equipped,
            taskGroups: groups,
            shopMedals: shopItems,
            shopPage: max(shop?.pageInfo?.cur ?? shop?.pagination?.page ?? requestedPage, 1),
            shopPageSize: pageSize,
            shopTotal: total,
            ownedMedals: owned,
            coinBalance: dto.wallet?.coin?.value
        )
    }

    static func shopPage(_ dto: MedalShopDTO, fallback: MedalCenter) -> MedalCenter {
        let pageSize = max(dto.pageInfo?.size ?? dto.pagination?.pageSize ?? fallback.shopPageSize, 1)
        let total = dto.pageInfo?.count ?? dto.pagination?.total ?? fallback.shopTotal
        let page = max(dto.pageInfo?.cur ?? dto.pagination?.page ?? fallback.shopPage + 1, 1)
        let items = dto.resolvedItems.compactMap { medal($0) }
        return MedalCenter(
            equippedLimit: fallback.equippedLimit,
            equippedCount: fallback.equippedCount,
            equippedMedals: fallback.equippedMedals,
            taskGroups: fallback.taskGroups,
            shopMedals: items.isEmpty ? fallback.shopMedals : items,
            shopPage: page,
            shopPageSize: pageSize,
            shopTotal: total,
            ownedMedals: fallback.ownedMedals,
            coinBalance: fallback.coinBalance
        )
    }
}
