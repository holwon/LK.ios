import Foundation

extension BFFAPIClient {
    func signInDetail() async throws -> SignInDetail {
        var body: [String: Any] = [:]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/welfare-sign-detail-v1", body: body, retryable: true)
        let dto = try decode(SignInDetailDTO.self, from: data)
        return SignInMappers.detail(dto)
    }

    func claimSignIn() async throws -> SignInClaimResult {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        let data = try await perform(
            path: "/api/bff/claim-welfare-sign-v1",
            body: ["security_key": key],
            retryable: false
        )
        let dto = try decode(SignInClaimDTO.self, from: data)
        return SignInMappers.claimResult(dto)
    }
}
