import Foundation

extension BFFAPIClient {
    func publicUserHome(uid: Int, page: Int, pageSize: Int) async throws -> PublicUserPage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        var body: [String: Any] = [
            "uid": uid,
            "page": uiPage - 1,
            "pageSize": size,
            "page_size": size
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/public-user-home-v1", body: body, retryable: true)
        let dto = try decode(PublicUserHomeDTO.self, from: data)
        return UserMappers.publicUserPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    func publicUserBookshelf(uid: Int, page: Int, pageSize: Int) async throws -> PublicBookshelfPage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        var body: [String: Any] = [
            "uid": uid,
            "page": uiPage - 1,
            "pageSize": size,
            "page_size": size
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/public-user-bookshelf-v1", body: body, retryable: true)
        let dto = try decode(PublicBookshelfDTO.self, from: data)
        return UserMappers.bookshelfPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    func userFollowing(uid: Int, page: Int, pageSize: Int) async throws -> FollowPage {
        try await followList(path: "/api/bff/user-following-v1", uid: uid, page: page, pageSize: pageSize)
    }

    func userFollowers(uid: Int, page: Int, pageSize: Int) async throws -> FollowPage {
        try await followList(path: "/api/bff/user-followers-v1", uid: uid, page: page, pageSize: pageSize)
    }

    func toggleUserFollow(uid: Int, follow: Bool) async throws -> UserFollowResult {
        var body: [String: Any] = [
            "uid": uid,
            "act": follow ? "follow" : "unfollow"
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/toggle-user-follow-v1", body: body, retryable: false)
        let dto = try decode(ToggleUserFollowDTO.self, from: data)
        return UserMappers.toggleFollowResult(dto, requestedFollow: follow)
    }

    func myProfile() async throws -> PublicUser {
        var body: [String: Any] = [:]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/my-profile-v1", body: body, retryable: true)
        let dto = try decode(MyProfileDTO.self, from: data)
        return UserMappers.myProfile(dto)
    }

    func userFeed(uid: Int, cursor: String?, page: Int, pageSize: Int) async throws -> DynamicPage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        let body: [String: Any] = [
            "author_uid": uid,
            "cursor": cursor ?? "",
            "page": uiPage,
            "page_size": size,
            "pageSize": size
        ]
        let data = try await perform(path: "/api/dynamic/get-user-feed-v1", body: body, retryable: true)
        let dto = try decode(DynamicPageDTO.self, from: data)
        return DynamicMappers.dynamicPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }

    private func followList(
        path: String,
        uid: Int,
        page: Int,
        pageSize: Int
    ) async throws -> FollowPage {
        let size = clampedPageSize(pageSize)
        let uiPage = max(page, 1)
        var body: [String: Any] = [
            "uid": uid,
            "page": uiPage,
            "pageSize": size,
            "page_size": size
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: path, body: body, retryable: true)
        let dto = try decode(FollowListDTO.self, from: data)
        return UserMappers.followPage(dto, requestedPage: uiPage, requestedPageSize: size)
    }
}
