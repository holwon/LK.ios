import Foundation

struct UploadImageResponseDTO: Decodable, Sendable {
    let url: FlexibleString?
    let resUrl: FlexibleString?
    let resPath: FlexibleString?
    let storedUrl: FlexibleString?
    let sourceUrl: FlexibleString?
    let width: FlexibleInt?
    let height: FlexibleInt?
    let resId: FlexibleString?
}

extension BFFAPIClient {
    func uploadImage(_ request: ImageUploadRequest) async throws -> UploadedMedia {
        guard let url = URL(string: baseURL.absoluteString + "/api/dynamic/upload-image-v1") else {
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
        if let key = await sessionProvider.securityKey(), !key.isEmpty {
            appendField(to: &body, boundary: boundary, name: "security_key", value: key)
        }
        appendField(to: &body, boundary: boundary, name: "scene", value: request.scene.rawValue)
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
        let dto = try decode(UploadImageResponseDTO.self, from: data)
        guard let media = Self.uploadedMedia(from: dto) else {
            throw APIError.decoding("上传响应缺少图片地址")
        }
        return media
    }

    static func uploadedMedia(from dto: UploadImageResponseDTO) -> UploadedMedia? {
        let primary = UploadedMediaURL.normalize(dto.url?.value)
            ?? UploadedMediaURL.normalize(dto.resUrl?.value)
            ?? UploadedMediaURL.normalize(dto.storedUrl?.value)
            ?? UploadedMediaURL.normalize(dto.sourceUrl?.value)
        guard let url = primary else {
            return nil
        }
        return UploadedMedia(
            url: url,
            resURL: UploadedMediaURL.normalize(dto.resUrl?.value),
            resPath: nilIfEmpty(dto.resPath?.value),
            storedURL: UploadedMediaURL.normalize(dto.storedUrl?.value),
            sourceURL: UploadedMediaURL.normalize(dto.sourceUrl?.value),
            width: dto.width?.value,
            height: dto.height?.value,
            resID: nilIfEmpty(dto.resId?.value)
        )
    }

    private static func nilIfEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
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
