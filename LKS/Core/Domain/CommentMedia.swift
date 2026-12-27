import Foundation

struct ComposerMention: Hashable, Sendable {
    let uid: Int
    let nickname: String
}

enum CommentMentionResolver {
    static func resolve(text: String, mentions: [ComposerMention], fallback: [Int]) -> [Int] {
        guard !mentions.isEmpty else {
            return fallback
        }
        var seen = Set<Int>()
        return mentions.compactMap { mention in
            guard text.contains("@\(mention.nickname)") else {
                return nil
            }
            return seen.insert(mention.uid).inserted ? mention.uid : nil
        }
    }

    static func activeQuery(in text: String) -> String? {
        guard let atIndex = text.lastIndex(of: "@") else {
            return nil
        }
        if atIndex > text.startIndex {
            let previous = text[text.index(before: atIndex)]
            if previous.isASCII, previous.isLetter || previous.isNumber {
                return nil
            }
        }
        let query = text[text.index(after: atIndex)...]
        if query.contains(where: { $0.isWhitespace || $0 == "@" }) {
            return nil
        }
        return String(query)
    }

    static func insertingMention(nickname: String, into text: String) -> String {
        if let atIndex = activeMentionStart(in: text) {
            return String(text[..<atIndex]) + "@\(nickname) "
        }
        return text + "@\(nickname) "
    }

    private static func activeMentionStart(in text: String) -> String.Index? {
        guard activeQuery(in: text) != nil, let atIndex = text.lastIndex(of: "@") else {
            return nil
        }
        return atIndex
    }
}

struct ComposerImageAttachment: Identifiable, Equatable, Sendable {
    enum Status: Equatable, Sendable {
        case uploading
        case uploaded(UploadedMedia)
        case failed(String)
    }

    let id: UUID
    let data: Data
    var status: Status

    init(id: UUID = UUID(), data: Data, status: Status = .uploading) {
        self.id = id
        self.data = data
        self.status = status
    }

    var uploadedMedia: UploadedMedia? {
        if case .uploaded(let media) = status {
            return media
        }
        return nil
    }

    var isUploading: Bool {
        status == .uploading
    }

    var failureMessage: String? {
        if case .failed(let message) = status {
            return message
        }
        return nil
    }
}

enum DynamicCommentMediaJSON {
    static func encode(_ media: [UploadedMedia]) -> String? {
        guard !media.isEmpty else {
            return nil
        }
        let items: [[String: Any]] = media.map { item in
            var object: [String: Any] = ["url": item.url.absoluteString]
            if let resURL = item.resURL {
                object["res_url"] = resURL.absoluteString
            }
            if let resPath = item.resPath, !resPath.isEmpty {
                object["res_path"] = resPath
            }
            if let storedURL = item.storedURL {
                object["stored_url"] = storedURL.absoluteString
            }
            if let sourceURL = item.sourceURL {
                object["source_url"] = sourceURL.absoluteString
            }
            if let width = item.width {
                object["width"] = width
            }
            if let height = item.height {
                object["height"] = height
            }
            if let resID = item.resID, !resID.isEmpty {
                object["res_id"] = resID
            }
            return object
        }
        guard JSONSerialization.isValidJSONObject(items),
              let data = try? JSONSerialization.data(withJSONObject: items, options: [.sortedKeys]),
              let string = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return string
    }
}

enum CommentMediaJSON {
    static func encode(_ media: [UploadedMedia]) -> String? {
        guard !media.isEmpty else {
            return nil
        }
        let items: [[String: Any]] = media.map { item in
            var object: [String: Any] = ["url": item.url.absoluteString]
            if let width = item.width {
                object["width"] = width
            }
            if let height = item.height {
                object["height"] = height
            }
            if let resID = item.resID, !resID.isEmpty {
                object["resId"] = resID
            }
            return object
        }
        guard JSONSerialization.isValidJSONObject(items),
              let data = try? JSONSerialization.data(withJSONObject: items, options: [.sortedKeys]),
              let string = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return string
    }

    static func decode(_ json: String?) -> [CommentMedia] {
        guard let json, !json.isEmpty, let data = json.data(using: .utf8) else {
            return []
        }
        guard let raw = try? JSONSerialization.jsonObject(with: data) else {
            return []
        }
        let items: [Any]
        if let array = raw as? [Any] {
            items = array
        } else if let object = raw as? [String: Any] {
            items = [object]
        } else {
            items = []
        }
        var seen = Set<String>()
        var result: [CommentMedia] = []
        for item in items {
            if let string = item as? String {
                if let url = UploadedMediaURL.normalize(string), seen.insert(url.absoluteString).inserted {
                    result.append(CommentMedia(url: url, width: nil, height: nil))
                }
                continue
            }
            guard let object = item as? [String: Any] else {
                continue
            }
            let rawURL = (object["url"] as? String)
                ?? (object["res_url"] as? String)
                ?? (object["resUrl"] as? String)
                ?? (object["stored_url"] as? String)
                ?? (object["storedUrl"] as? String)
                ?? (object["source_url"] as? String)
                ?? (object["sourceUrl"] as? String)
            guard let url = UploadedMediaURL.normalize(rawURL),
                  seen.insert(url.absoluteString).inserted else {
                continue
            }
            result.append(
                CommentMedia(
                    url: url,
                    width: intValue(object["width"]),
                    height: intValue(object["height"])
                )
            )
        }
        return result
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber {
            return number.intValue
        }
        if let string = value as? String {
            return Int(string.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }
}
