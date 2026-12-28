import Foundation

extension BFFAPIClient {
    func myMedalCenter(page: Int, pageSize: Int) async throws -> MedalCenter {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let size = min(max(pageSize, 1), 50)
        let uiPage = max(page, 1)
        let body: [String: Any] = [
            "security_key": key,
            "page": uiPage,
            "pageSize": size
        ]
        let data = try await perform(path: "/api/bff/my-medal-center-v1", body: body, retryable: true)
        let dto = try decode(MedalCenterDTO.self, from: data)
        return MedalMappers.center(dto, requestedPage: uiPage)
    }

    func myMedals() async throws -> [Medal] {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let data = try await perform(
            path: "/api/bff/my-medals-v1",
            body: ["security_key": key],
            retryable: true
        )
        let envelope = try? decode(MedalListEnvelopeDTO.self, from: data)
        let items = envelope?.resolvedItems ?? (try? decode([MedalItemDTO].self, from: data)) ?? []
        return items.compactMap { MedalMappers.medal($0) }
    }

    func toggleMedal(medalID: String, act: MedalToggleAction) async throws {
        try await medalWrite(
            path: "/api/bff/toggle-my-medal-v1",
            fields: ["medal_id": medalID, "act": act.rawValue]
        )
    }

    func claimMedal(taskID: String) async throws {
        try await medalWrite(
            path: "/api/bff/claim-my-medal-v1",
            fields: ["task_id": taskID]
        )
    }

    func exchangeMedal(goodsID: String) async throws {
        try await medalWrite(
            path: "/api/bff/exchange-my-medal-v1",
            fields: ["goods_id": goodsID]
        )
    }

    private func medalWrite(path: String, fields: [String: String]) async throws {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        var body: [String: Any] = ["security_key": key]
        for (key, value) in fields {
            body[key] = value
        }
        _ = try await perform(path: path, body: body, retryable: false)
    }
}

struct MedalListEnvelopeDTO: Decodable, Sendable {
    let list: [MedalItemDTO]?
    let items: [MedalItemDTO]?
    let medals: [MedalItemDTO]?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let array = try? container.decode([MedalItemDTO].self) {
            list = array
            items = nil
            medals = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        list = try? container.decodeIfPresent([MedalItemDTO].self, forKey: .list)
        items = try? container.decodeIfPresent([MedalItemDTO].self, forKey: .items)
        medals = try? container.decodeIfPresent([MedalItemDTO].self, forKey: .medals)
    }

    private enum CodingKeys: String, CodingKey {
        case list, items, medals
    }

    var resolvedItems: [MedalItemDTO] {
        list ?? items ?? medals ?? []
    }
}
