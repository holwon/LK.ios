import Foundation

extension BFFAPIClient {
    func updateMyProfile(nickname: String?, signature: String?) async throws -> ProfileUpdateResult {
        guard let key = await sessionProvider.securityKey() else {
            throw APIError.unauthorized
        }
        var body: [String: Any] = ["security_key": key]
        if let nickname {
            body["nickname"] = nickname
        }
        if let signature {
            body["signature"] = signature
        }
        let data = try await perform(path: "/api/bff/update-my-profile-v1", body: body, retryable: false)
        guard let dto = try? decode(UpdateMyProfileDTO.self, from: data) else {
            return ProfileUpdateResult()
        }
        return ProfileMappers.updateResult(dto)
    }

    func uploadMyAvatar(_ request: ImageUploadRequest) async throws -> URL? {
        guard let key = await sessionProvider.securityKey(), !key.isEmpty else {
            throw APIError.unauthorized
        }
        guard let url = URL(string: baseURL.absoluteString + "/api/bff/upload-my-avatar-v1") else {
            throw APIError.network("无效的请求地址")
        }
        let boundary = "LKSBoundary-\(UUID().uuidString)"
        var body = Data()
        appendPart(
            to: &body,
            boundary: boundary,
            name: "file",
            filename: request.filename,
            contentType: request.contentType,
            data: request.data
        )
        appendField(to: &body, boundary: boundary, name: "security_key", value: key)
        appendField(to: &body, boundary: boundary, name: "scene", value: ImageUploadScene.userAvatar.rawValue)
        body.append(contentsOf: "--\(boundary)--\r\n".utf8)

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = 60
        urlRequest.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        urlRequest.setValue("https://www.lightnovel.fun", forHTTPHeaderField: "Origin")
        urlRequest.setValue("https://www.lightnovel.fun/", forHTTPHeaderField: "Referer")
        urlRequest.setValue("LKS/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        urlRequest.httpBody = body

        let data = try await execute(urlRequest)
        if let dto = try? decode(UploadAvatarResponseDTO.self, from: data),
           let avatarURL = CommunityMappers.url(dto.resolvedURL) {
            return avatarURL
        }
        if let profile = try? await myProfile() {
            return profile.avatarURL
        }
        return nil
    }

    private func appendField(to body: inout Data, boundary: String, name: String, value: String) {
        body.append(contentsOf: "--\(boundary)\r\n".utf8)
        body.append(contentsOf: "Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8)
        body.append(contentsOf: "\(value)\r\n".utf8)
    }

    private func appendPart(
        to body: inout Data,
        boundary: String,
        name: String,
        filename: String,
        contentType: String,
        data: Data
    ) {
        body.append(contentsOf: "--\(boundary)\r\n".utf8)
        body.append(
            contentsOf: "Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\n".utf8
        )
        body.append(contentsOf: "Content-Type: \(contentType)\r\n\r\n".utf8)
        body.append(data)
        body.append(contentsOf: "\r\n".utf8)
    }
}
