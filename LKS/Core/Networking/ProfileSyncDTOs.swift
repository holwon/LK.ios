import Foundation

struct UpdateMyProfileDTO: Decodable, Sendable {
    let nickname: FlexibleString?
    let signature: FlexibleString?
    let avatarUrl: String?
    let avatar_url: String?
    let user: UserProfileObjectDTO?
    let profile: UserProfileObjectDTO?

    var resolvedNickname: String? {
        firstNonEmpty([nickname?.value, user?.nickname?.value, profile?.nickname?.value])
    }

    var resolvedSignature: String? {
        firstNonEmpty([signature?.value, user?.signature?.value, profile?.signature?.value])
    }

    var resolvedAvatarURL: String? {
        firstNonEmpty([
            avatarUrl,
            avatar_url,
            user?.avatar,
            user?.avatarUrl,
            profile?.avatar,
            profile?.avatarUrl
        ])
    }

    private func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}

struct UploadAvatarResponseDTO: Decodable, Sendable {
    let url: FlexibleString?
    let resUrl: FlexibleString?
    let avatarUrl: FlexibleString?
    let avatar_url: FlexibleString?
    let storedUrl: FlexibleString?
    let sourceUrl: FlexibleString?

    var resolvedURL: String? {
        firstNonEmpty([
            url?.value,
            resUrl?.value,
            avatarUrl?.value,
            avatar_url?.value,
            storedUrl?.value,
            sourceUrl?.value
        ])
    }

    private func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}

struct SubmitPollVoteResponseDTO: Decodable, Sendable {
    let dynamic: DynamicItemDTO?
    let detail: DynamicItemDTO?
    let item: DynamicItemDTO?
    let poll: DynamicPollDTO?
    let vote: DynamicPollDTO?
    let pollJson: FlexibleObject<DynamicPollDTO>?
}

struct PublishRepostResponseDTO: Decodable, Sendable {
    let dynamicId: FlexibleInt?
    let dynamic_id: FlexibleInt?
    let quoteDynamicId: FlexibleInt?
    let quote_dynamic_id: FlexibleInt?
    let noop: FlexibleBool?
    let dynamic: DynamicItemDTO?
}

enum ProfileMappers {
    static func updateResult(_ dto: UpdateMyProfileDTO) -> ProfileUpdateResult {
        ProfileUpdateResult(
            nickname: dto.resolvedNickname,
            signature: dto.resolvedSignature,
            avatarURL: CommunityMappers.url(dto.resolvedAvatarURL)
        )
    }

    static func pollVote(
        _ dto: SubmitPollVoteResponseDTO
    ) -> (item: DynamicItem?, poll: DynamicPoll?) {
        let item = DynamicMappers.dynamicDetail(
            DynamicDetailEnvelopeDTO(dynamic: dto.dynamic, detail: dto.detail, item: dto.item)
        )
        let poll = DynamicMappers.poll(dto.poll ?? dto.vote ?? dto.pollJson?.value)
        return (item, poll)
    }

    static func repostResult(_ dto: PublishRepostResponseDTO) -> RepostResult {
        let item = dto.dynamic.flatMap(DynamicMappers.dynamicItem)
        return RepostResult(
            dynamicID: dto.dynamicId?.value ?? dto.dynamic_id?.value ?? item?.id,
            quoteDynamicID: dto.quoteDynamicId?.value ?? dto.quote_dynamic_id?.value,
            noop: dto.noop?.value ?? false,
            item: item
        )
    }
}
