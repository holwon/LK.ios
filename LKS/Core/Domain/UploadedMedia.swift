import Foundation

enum ImageUploadScene: String, Hashable, Sendable {
    case bookComment = "book_comment"
    case dynamic = "dynamic"
    case userAvatar = "user_avatar"
}

struct ImageUploadRequest: Hashable, Sendable {
    let data: Data
    let filename: String
    let contentType: String
    let scene: ImageUploadScene

    init(
        data: Data,
        filename: String = "image.jpg",
        contentType: String = "image/jpeg",
        scene: ImageUploadScene = .bookComment
    ) {
        self.data = data
        self.filename = filename
        self.contentType = contentType
        self.scene = scene
    }
}

struct UploadedMedia: Hashable, Sendable {
    let url: URL
    let resURL: URL?
    let resPath: String?
    let storedURL: URL?
    let sourceURL: URL?
    let width: Int?
    let height: Int?
    let resID: String?

    init(
        url: URL,
        resURL: URL? = nil,
        resPath: String? = nil,
        storedURL: URL? = nil,
        sourceURL: URL? = nil,
        width: Int? = nil,
        height: Int? = nil,
        resID: String? = nil
    ) {
        self.url = url
        self.resURL = resURL
        self.resPath = resPath
        self.storedURL = storedURL
        self.sourceURL = sourceURL
        self.width = width
        self.height = height
        self.resID = resID
    }
}

enum UploadedMediaURL {
    static func normalize(_ raw: String?) -> URL? {
        guard let raw else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        let decoded = trimmed.replacingOccurrences(of: "&amp;", with: "&")
        if decoded.hasPrefix("//") {
            return URL(string: "https:" + decoded)
        }
        if decoded.hasPrefix("/") {
            return URL(string: "https://www.lightnovel.fun" + decoded)
        }
        return URL(string: decoded)
    }
}
