import Foundation
import XCTest
@testable import LKS

@MainActor
final class UploadAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testUploadImageSendsMultipartContractAndMapsResponse() async throws {
        var captured: URLRequest?
        MockURLProtocol.handler = { request in
            captured = request
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "url": "https://img.example.test/1.jpg",
                "res_url": "https://cdn.example.test/1.jpg",
                "res_path": "/uploads/1.jpg",
                "stored_url": "https://store.example.test/1.jpg",
                "source_url": "https://source.example.test/1.jpg",
                "width": 1600,
                "height": 1200,
                "res_id": "res-1"
              }
            }
            """)
        }
        let client = makeClient(securityKey: "secret-key")
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0xFF, 0xD9])

        let media = try await client.uploadImage(
            ImageUploadRequest(data: jpeg, filename: "image.jpg", contentType: "image/jpeg", scene: .bookComment)
        )

        let request = try XCTUnwrap(captured)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.host, "main.example.test")
        XCTAssertEqual(request.url?.path, "/api/pc-proxy/api/dynamic/upload-image-v1")

        let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
        let boundary = String(contentType.dropFirst("multipart/form-data; boundary=".count))
        XCTAssertFalse(boundary.isEmpty)

        let body = try Self.requestBody(request)
        let parts = Self.multipartParts(body: body, boundary: boundary)

        let file = try XCTUnwrap(parts.first { $0.name == "file" })
        XCTAssertEqual(file.filename, "image.jpg")
        XCTAssertEqual(file.contentType, "image/jpeg")
        XCTAssertEqual(file.data, jpeg)
        XCTAssertEqual(parts.first { $0.name == "security_key" }?.text, "secret-key")
        XCTAssertEqual(parts.first { $0.name == "scene" }?.text, "book_comment")

        XCTAssertEqual(media.url.absoluteString, "https://img.example.test/1.jpg")
        XCTAssertEqual(media.resURL?.absoluteString, "https://cdn.example.test/1.jpg")
        XCTAssertEqual(media.resPath, "/uploads/1.jpg")
        XCTAssertEqual(media.storedURL?.absoluteString, "https://store.example.test/1.jpg")
        XCTAssertEqual(media.sourceURL?.absoluteString, "https://source.example.test/1.jpg")
        XCTAssertEqual(media.width, 1600)
        XCTAssertEqual(media.height, 1200)
        XCTAssertEqual(media.resID, "res-1")
    }

    func testUploadImageFallsBackToResURLAndNormalizesRelativeURL() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "res_url": "//cdn.example.test/fallback.jpg",
                "width": "1280",
                "height": 720,
                "res_id": 66
              }
            }
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        let media = try await client.uploadImage(ImageUploadRequest(data: Data([1, 2, 3])))

        XCTAssertEqual(media.url.absoluteString, "https://cdn.example.test/fallback.jpg")
        XCTAssertEqual(media.width, 1280)
        XCTAssertEqual(media.height, 720)
        XCTAssertEqual(media.resID, "66")
        XCTAssertEqual(media.resURL?.absoluteString, "https://cdn.example.test/fallback.jpg")
        XCTAssertNil(media.resPath)
    }

    func testUploadImageDynamicSceneAndFailureDoesNotRetry() async throws {
        var requests: [URLRequest] = []
        var attempts = 0
        MockURLProtocol.handler = { request in
            attempts += 1
            requests.append(request)
            throw URLError(.timedOut)
        }
        let client = makeClient(securityKey: "secret-key")

        do {
            _ = try await client.uploadImage(ImageUploadRequest(data: Data([9]), scene: .dynamic))
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .timeout)
        }

        XCTAssertEqual(attempts, 1)
        let request = try XCTUnwrap(requests.first)
        let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
        let boundary = String(contentType.dropFirst("multipart/form-data; boundary=".count))
        let body = try Self.requestBody(request)
        let parts = Self.multipartParts(body: body, boundary: boundary)
        XCTAssertEqual(parts.first { $0.name == "scene" }?.text, "dynamic")
        XCTAssertEqual(parts.first { $0.name == "file" }?.data, Data([9]))
    }

    func testUploadImageThrowsDecodingWhenURLMissing() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 0, "data": {"width": 100, "height": 100}}
            """)
        }
        let client = makeClient(securityKey: "secret-key")

        do {
            _ = try await client.uploadImage(ImageUploadRequest(data: Data([1])))
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            guard case .decoding = error else {
                return XCTFail("应为 decoding 错误，实际 \(error)")
            }
        }
    }

    func testUploadImageSurfacesUnauthorizedAndBusinessErrors() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 8, "message": "请先登录"}
            """)
        }
        let client = makeClient()
        do {
            _ = try await client.uploadImage(ImageUploadRequest(data: Data([1])))
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .unauthorized)
        }

        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {"code": 4, "message": "图片格式不支持"}
            """)
        }
        do {
            _ = try await client.uploadImage(ImageUploadRequest(data: Data([1])))
            XCTFail("应当抛出错误")
        } catch let error as APIError {
            XCTAssertEqual(error, .business(code: 4, message: "图片格式不支持"))
        }
    }

    func testUploadMyAvatarSendsUserAvatarSceneAndFallsBackToProfile() async throws {
        var requests: [URLRequest] = []
        var responseIndex = 0
        MockURLProtocol.handler = { request in
            requests.append(request)
            responseIndex += 1
            if responseIndex == 1 {
                return Self.response(json: #"{"code": 0, "data": {}}"#)
            }
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "profile": {
                  "uid": 42,
                  "nickname": "ccvon",
                  "avatar": "https://api.lightnovel.fun/avatar.png"
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "avatar-key")
        let png = Data([0x89, 0x50, 0x4E, 0x47])

        let url = try await client.uploadMyAvatar(
            ImageUploadRequest(data: png, filename: "avatar.png", contentType: "image/png", scene: .userAvatar)
        )

        XCTAssertEqual(url?.absoluteString, "https://api.lightnovel.fun/avatar.png")
        XCTAssertEqual(requests.first?.url?.path, "/api/pc-proxy/api/bff/upload-my-avatar-v1")
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests.last?.url?.path, "/api/pc-proxy/api/bff/my-profile-v1")
        let request = try XCTUnwrap(requests.first)
        let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
        let boundary = String(contentType.dropFirst("multipart/form-data; boundary=".count))
        let body = try Self.requestBody(request)
        let parts = Self.multipartParts(body: body, boundary: boundary)
        XCTAssertEqual(parts.first { $0.name == "file" }?.filename, "avatar.png")
        XCTAssertEqual(parts.first { $0.name == "file" }?.contentType, "image/png")
        XCTAssertEqual(parts.first { $0.name == "file" }?.data, png)
        XCTAssertEqual(parts.first { $0.name == "security_key" }?.text, "avatar-key")
        XCTAssertEqual(parts.first { $0.name == "scene" }?.text, "user_avatar")
    }

    private func makeClient(securityKey: String? = nil) -> BFFAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://main.example.test/api/pc-proxy")!,
            commentBaseURL: URL(string: "https://comment.example.test/pc-comment-proxy")!,
            session: URLSession(configuration: configuration),
            sessionProvider: StaticSessionProvider(key: securityKey)
        )
    }

    private struct MultipartPart {
        let name: String
        let filename: String?
        let contentType: String?
        let data: Data

        var text: String {
            String(data: data, encoding: .utf8) ?? ""
        }
    }

    private static func multipartParts(body: Data, boundary: String) -> [MultipartPart] {
        let marker = Data("--\(boundary)".utf8)
        var parts: [MultipartPart] = []
        var cursor = body.startIndex
        while let range = body.range(of: marker, in: cursor..<body.endIndex) {
            let partStart = range.upperBound
            let nextMarker = body.range(of: marker, in: partStart..<body.endIndex)
            guard let nextMarker else {
                break
            }
            var partData = body.subdata(in: partStart..<nextMarker.lowerBound)
            if partData.starts(with: Data("\r\n".utf8)) {
                partData = partData.dropFirst(2)
            }
            if partData.count >= 2, partData.suffix(2) == Data("\r\n".utf8) {
                partData = partData.dropLast(2)
            }
            let headerSeparator = Data("\r\n\r\n".utf8)
            if let headerRange = partData.range(of: headerSeparator) {
                let headerText = String(data: partData[..<headerRange.lowerBound], encoding: .utf8) ?? ""
                let content = Data(partData[headerRange.upperBound...])
                let headers = headerText.components(separatedBy: "\r\n")
                let disposition = headers.first { $0.lowercased().hasPrefix("content-disposition:") } ?? ""
                let name = Self.headerParameter("name", in: disposition) ?? ""
                let filename = Self.headerParameter("filename", in: disposition)
                let partContentType = headers
                    .first { $0.lowercased().hasPrefix("content-type:") }?
                    .components(separatedBy: ":")
                    .dropFirst()
                    .joined(separator: ":")
                    .trimmingCharacters(in: .whitespaces)
                parts.append(MultipartPart(
                    name: name,
                    filename: filename,
                    contentType: partContentType,
                    data: content
                ))
            }
            cursor = nextMarker.lowerBound
        }
        return parts
    }

    private static func headerParameter(_ key: String, in header: String) -> String? {
        for component in header.components(separatedBy: ";") {
            let trimmed = component.trimmingCharacters(in: .whitespaces)
            let prefix = "\(key)="
            guard trimmed.hasPrefix(prefix) else { continue }
            var value = String(trimmed.dropFirst(prefix.count))
            if value.hasPrefix("\""), value.hasSuffix("\""), value.count >= 2 {
                value = String(value.dropFirst().dropLast())
            }
            return value
        }
        return nil
    }


    private static func requestBody(_ request: URLRequest) throws -> Data {
        if let data = request.httpBody {
            return data
        }
        let stream = try XCTUnwrap(request.httpBodyStream)
        stream.open()
        defer { stream.close() }
        var buffer = [UInt8](repeating: 0, count: 4096)
        var collected = Data()
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else {
                break
            }
            collected.append(buffer, count: count)
        }
        return collected
    }

    private static func response(json: String, statusCode: Int = 200) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: URL(string: "https://main.example.test")!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, Data(json.utf8))
    }
}
