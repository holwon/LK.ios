import Foundation

protocol SignInAPI: Sendable {
    func signInDetail() async throws -> SignInDetail
    func claimSignIn() async throws -> SignInClaimResult
}
