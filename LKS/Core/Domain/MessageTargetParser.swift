import Foundation

struct MessageTargetFields: Hashable, Sendable {
    var targetType: String?
    var targetURL: String?
    var contentTargetURL: String?
    var quoteTargetURL: String?
    var relatedTargetURL: String?
    var targetBookID: Int?
    var targetVolumeID: Int?
    var targetChapterID: Int?
    var targetDynamicID: Int?
    var targetCommentID: Int?
    var targetReplyID: Int?
    var rootCommentID: Int?
    var targetUserID: Int?
    var targetID: Int?
    var jumpType: String?
    var jumpTarget: String?
    var jumpValue: String?
    var paragraphNo: Int?
    var paragraphHash: String?
    var bodyVersion: Int?
    var sourceUserUID: Int?
    var category: MessageCategory?

    init(
        targetType: String? = nil,
        targetURL: String? = nil,
        contentTargetURL: String? = nil,
        quoteTargetURL: String? = nil,
        relatedTargetURL: String? = nil,
        targetBookID: Int? = nil,
        targetVolumeID: Int? = nil,
        targetChapterID: Int? = nil,
        targetDynamicID: Int? = nil,
        targetCommentID: Int? = nil,
        targetReplyID: Int? = nil,
        rootCommentID: Int? = nil,
        targetUserID: Int? = nil,
        targetID: Int? = nil,
        jumpType: String? = nil,
        jumpTarget: String? = nil,
        jumpValue: String? = nil,
        paragraphNo: Int? = nil,
        paragraphHash: String? = nil,
        bodyVersion: Int? = nil,
        sourceUserUID: Int? = nil,
        category: MessageCategory? = nil
    ) {
        self.targetType = targetType
        self.targetURL = targetURL
        self.contentTargetURL = contentTargetURL
        self.quoteTargetURL = quoteTargetURL
        self.relatedTargetURL = relatedTargetURL
        self.targetBookID = targetBookID
        self.targetVolumeID = targetVolumeID
        self.targetChapterID = targetChapterID
        self.targetDynamicID = targetDynamicID
        self.targetCommentID = targetCommentID
        self.targetReplyID = targetReplyID
        self.rootCommentID = rootCommentID
        self.targetUserID = targetUserID
        self.targetID = targetID
        self.jumpType = jumpType
        self.jumpTarget = jumpTarget
        self.jumpValue = jumpValue
        self.paragraphNo = paragraphNo
        self.paragraphHash = paragraphHash
        self.bodyVersion = bodyVersion
        self.sourceUserUID = sourceUserUID
        self.category = category
    }
}

struct MessageTargetResolution: Hashable, Sendable {
    let target: MessageTarget
    let bookID: Int?
    let volumeID: Int?
    let chapterID: Int?
    let dynamicID: Int?
    let commentID: Int?
    let replyID: Int?
    let rootCommentID: Int?
    let userID: Int?
    let paragraphNo: Int?
    let paragraphHash: String?
    let bodyVersion: Int?
}

enum MessageTargetParser {
    static func target(_ fields: MessageTargetFields) -> MessageTarget {
        resolve(fields).target
    }

    static func resolve(_ fields: MessageTargetFields) -> MessageTargetResolution {
        var bookID = positive(fields.targetBookID)
        var volumeID = positive(fields.targetVolumeID)
        var chapterID = positive(fields.targetChapterID)
        var dynamicID = positive(fields.targetDynamicID)
        var commentID = positive(fields.targetCommentID)
        var replyID = positive(fields.targetReplyID)
        var rootCommentID = positive(fields.rootCommentID)
        var userID = positive(fields.targetUserID)
        var paragraphNo = positive(fields.paragraphNo)
        var paragraphHash = nonEmpty(fields.paragraphHash)
        var bodyVersion = positive(fields.bodyVersion)
        var urlHint: String?
        var urlIsChapterPath = false

        let urlCandidates = [
            fields.targetURL,
            fields.contentTargetURL,
            fields.quoteTargetURL,
            fields.relatedTargetURL,
            fields.jumpTarget,
            fields.jumpValue
        ].compactMap { $0 }

        for raw in urlCandidates {
            guard let parsed = parseURL(raw) else {
                continue
            }
            if bookID == nil { bookID = parsed.bookID }
            if volumeID == nil { volumeID = parsed.volumeID }
            if chapterID == nil { chapterID = parsed.chapterID }
            if dynamicID == nil { dynamicID = parsed.dynamicID }
            if commentID == nil { commentID = parsed.commentID }
            if replyID == nil { replyID = parsed.replyID }
            if rootCommentID == nil { rootCommentID = parsed.rootCommentID }
            if userID == nil { userID = parsed.userID }
            if paragraphNo == nil { paragraphNo = parsed.paragraphNo }
            if paragraphHash == nil { paragraphHash = parsed.paragraphHash }
            if bodyVersion == nil { bodyVersion = parsed.bodyVersion }
            if urlHint == nil { urlHint = parsed.typeHint }
            if parsed.isChapterPath { urlIsChapterPath = true }
        }

        let jump = parseJump(fields: fields)
        if bookID == nil { bookID = jump.bookID }
        if volumeID == nil { volumeID = jump.volumeID }
        if chapterID == nil { chapterID = jump.chapterID }
        if dynamicID == nil { dynamicID = jump.dynamicID }
        if commentID == nil { commentID = jump.commentID }
        if replyID == nil { replyID = jump.replyID }
        if userID == nil { userID = jump.userID }
        if paragraphNo == nil { paragraphNo = jump.paragraphNo }

        if commentID == nil {
            commentID = rootCommentID ?? replyID
        }
        if rootCommentID == nil, let commentID, replyID != nil {
            rootCommentID = commentID
        }

        let typeHint = normalizedKind(fields.targetType)
            ?? normalizedKind(urlHint)
            ?? normalizedKind(fields.jumpType)
            ?? jump.kind

        let isParagraphHint = contains(typeHint, "paragraph") || contains(typeHint, "段评") || contains(typeHint, "chapter")
        let isVolumeHint = contains(typeHint, "volume") && !isParagraphHint
        let isRatingHint = contains(typeHint, "rating")
        let isDynamicHint = contains(typeHint, "dynamic")
        let isUserHint = contains(typeHint, "user") || contains(typeHint, "fan") || contains(typeHint, "follow") || contains(typeHint, "member") || contains(typeHint, "profile")
        let isBookHint = (typeHint == "book" || typeHint == "article" || typeHint == "work" || typeHint == "book_detail")
        let isCommentHint = contains(typeHint, "comment") || contains(typeHint, "reply") || contains(typeHint, "mention")

        let target: MessageTarget
        if isUserHint, let userID {
            target = .user(uid: userID)
        } else if let dynamicID, isDynamicHint || !isUserHint {
            let resolvedComment = replyID ?? commentID ?? 0
            target = .dynamicComment(dynamicID: dynamicID, commentID: resolvedComment)
        } else if let bookID, let chapterID,
                  isParagraphHint || (volumeID == nil && (paragraphNo != nil || paragraphHash != nil || urlIsChapterPath)) {
            target = .paragraphComment(bookID: bookID, chapterID: chapterID, paragraphNo: paragraphNo ?? 0)
        } else if let bookID, let volumeID, volumeID > 0 {
            target = .bookComment(bookID: bookID, volumeID: volumeID, commentID: commentID ?? 0)
        } else if let bookID, let chapterID {
            target = .paragraphComment(bookID: bookID, chapterID: chapterID, paragraphNo: paragraphNo ?? 0)
        } else if let bookID {
            if isRatingHint {
                target = .ratingComment(bookID: bookID, commentID: commentID ?? 0)
            } else if isBookHint && !isCommentHint && commentID == nil && volumeID == nil && chapterID == nil {
                target = .book(bookID: bookID)
            } else if commentID != nil || isCommentHint || isVolumeHint {
                target = .bookComment(bookID: bookID, volumeID: volumeID ?? 0, commentID: commentID ?? 0)
            } else {
                target = .book(bookID: bookID)
            }
        } else if let userID {
            target = .user(uid: userID)
        } else if let sourceUserUID = positive(fields.sourceUserUID),
                  fields.category == .fan || fields.category == .dm || fields.category == .like {
            target = .user(uid: sourceUserUID)
            userID = sourceUserUID
        } else {
            target = .none
        }

        return MessageTargetResolution(
            target: target,
            bookID: bookID,
            volumeID: volumeID,
            chapterID: chapterID,
            dynamicID: dynamicID,
            commentID: commentID,
            replyID: replyID,
            rootCommentID: rootCommentID,
            userID: userID,
            paragraphNo: paragraphNo,
            paragraphHash: paragraphHash,
            bodyVersion: bodyVersion
        )
    }

    private struct ParsedURL {
        var bookID: Int?
        var volumeID: Int?
        var chapterID: Int?
        var dynamicID: Int?
        var commentID: Int?
        var replyID: Int?
        var rootCommentID: Int?
        var userID: Int?
        var paragraphNo: Int?
        var paragraphHash: String?
        var bodyVersion: Int?
        var typeHint: String?
        var isChapterPath = false
    }

    private struct JumpResult {
        var bookID: Int?
        var volumeID: Int?
        var chapterID: Int?
        var dynamicID: Int?
        var commentID: Int?
        var replyID: Int?
        var userID: Int?
        var paragraphNo: Int?
        var kind: String?
    }

    private static func parseURL(_ raw: String) -> ParsedURL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "&amp;", with: "&")
        guard !trimmed.isEmpty else {
            return nil
        }
        let strings = trimmed.split(separator: " ").map(String.init)
        guard let first = strings.first else {
            return nil
        }
        let candidate: String
        if first.hasPrefix("//") {
            candidate = "https:" + first
        } else if first.hasPrefix("/") {
            candidate = "https://www.lightnovel.fun" + first
        } else if first.contains("://") {
            candidate = first
        } else if first.contains(".") || first.lowercased().hasPrefix("www.") {
            candidate = "https://" + first
        } else if first.contains("?") || first.contains("#") {
            candidate = "https://www.lightnovel.fun/" + first
        } else {
            return nil
        }
        guard let components = URLComponents(string: candidate) else {
            return nil
        }
        var parsed = ParsedURL()

        var segments = components.path
            .split(separator: "/")
            .map { String($0).removingPercentEncoding ?? String($0) }
            .map { $0.lowercased() }
        if let scheme = components.scheme?.lowercased(), scheme != "http", scheme != "https",
           let host = components.host?.lowercased(), !host.isEmpty {
            segments.insert(host, at: 0)
        }
        while let first = segments.first, ["cn", "zh", "zh-cn", "en", "ja", "jp", "tw"].contains(first) {
            segments.removeFirst()
        }

        var index = 0
        while index < segments.count {
            let segment = segments[index]
            if let value = Int(segment) {
                if index > 0 {
                    applyPathKind(segments[index - 1], value: value, to: &parsed)
                }
                index += 1
                continue
            }
            if let (kind, value) = splitKindNumber(segment) {
                applyPathKind(kind, value: value, to: &parsed)
                index += 1
                continue
            }
            if ["book", "volume", "chapter", "dynamic", "dynamics", "feed", "post", "user", "users", "profile", "member", "comment", "comments", "reply"].contains(segment) {
                if index + 1 < segments.count, let value = Int(segments[index + 1]) {
                    applyPathKind(segment, value: value, to: &parsed)
                    index += 2
                    continue
                }
            }
            index += 1
        }

        let queryItems = components.queryItems ?? []
        for item in queryItems {
            let name = item.name.lowercased().replacingOccurrences(of: "-", with: "_")
            let value = item.value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !value.isEmpty else {
                continue
            }
            switch name {
            case "book_id", "bookid", "book", "aid", "article_id":
                parsed.bookID = parsed.bookID ?? Int(value)
            case "volume_id", "volumeid", "volume":
                parsed.volumeID = parsed.volumeID ?? Int(value)
            case "chapter_id", "chapterid", "chapter", "chapter_no":
                parsed.chapterID = parsed.chapterID ?? Int(value)
                if parsed.chapterID != nil {
                    parsed.isChapterPath = true
                }
            case "dynamic_id", "dynamicid", "dynamic", "feed_id", "post_id", "did":
                parsed.dynamicID = parsed.dynamicID ?? Int(value)
            case "comment_id", "commentid", "comment":
                parsed.commentID = parsed.commentID ?? Int(value)
            case "reply_id", "replyid", "reply":
                parsed.replyID = parsed.replyID ?? Int(value)
            case "root_comment_id", "root_comment", "root_id":
                parsed.rootCommentID = parsed.rootCommentID ?? Int(value)
            case "uid", "user_id", "userid", "user", "author_id":
                parsed.userID = parsed.userID ?? Int(value)
            case "paragraph_no", "paragraphno", "paragraph", "para", "p", "pn", "paragraph_index":
                parsed.paragraphNo = parsed.paragraphNo ?? Int(value)
            case "paragraph_hash", "hash", "phash":
                parsed.paragraphHash = parsed.paragraphHash ?? value
            case "body_version", "bodyversion":
                parsed.bodyVersion = parsed.bodyVersion ?? Int(value)
            case "target_type", "type", "kind":
                if parsed.typeHint == nil {
                    parsed.typeHint = value
                }
            case "rating":
                if value == "1", parsed.typeHint == nil {
                    parsed.typeHint = "rating_comment"
                }
            default:
                break
            }
        }

        if let fragment = components.fragment?.trimmingCharacters(in: .whitespacesAndNewlines), !fragment.isEmpty {
            let lower = fragment.lowercased()
            if let (kind, value) = splitKindNumber(lower) {
                switch kind {
                case "comment", "reply":
                    if parsed.commentID == nil {
                        parsed.commentID = value
                    } else if parsed.commentID != value && parsed.replyID == nil {
                        parsed.replyID = value
                    }
                case "paragraph", "para", "p":
                    parsed.paragraphNo = parsed.paragraphNo ?? value
                case "book":
                    parsed.bookID = parsed.bookID ?? value
                case "chapter":
                    parsed.chapterID = parsed.chapterID ?? value
                    parsed.isChapterPath = true
                case "dynamic":
                    parsed.dynamicID = parsed.dynamicID ?? value
                case "user":
                    parsed.userID = parsed.userID ?? value
                default:
                    break
                }
            }
        }
        if parsed.commentID == nil, let root = parsed.rootCommentID {
            parsed.commentID = root
        }
        if parsed.commentID == nil, let replyID = parsed.replyID {
            parsed.commentID = replyID
        }
        if let commentID = parsed.commentID, parsed.replyID != nil, parsed.rootCommentID == nil {
            parsed.rootCommentID = commentID
        }

        guard parsed.bookID != nil || parsed.volumeID != nil || parsed.chapterID != nil
            || parsed.dynamicID != nil || parsed.userID != nil || parsed.commentID != nil
            || parsed.paragraphNo != nil
        else {
            return nil
        }
        return parsed
    }

    private static func applyPathKind(_ rawKind: String, value: Int, to parsed: inout ParsedURL) {
        let kind = rawKind.lowercased()
        switch kind {
        case "book", "books", "article", "articles", "work":
            parsed.bookID = parsed.bookID ?? value
        case "volume", "volumes", "vol":
            parsed.volumeID = parsed.volumeID ?? value
        case "chapter", "chapters", "chap":
            parsed.chapterID = parsed.chapterID ?? value
            parsed.isChapterPath = true
        case "dynamic", "dynamics", "feed", "feeds", "post", "posts", "d":
            parsed.dynamicID = parsed.dynamicID ?? value
        case "user", "users", "u", "profile", "profiles", "member", "members":
            parsed.userID = parsed.userID ?? value
        case "comment", "comments", "reply", "replies":
            if parsed.commentID == nil {
                parsed.commentID = value
            } else if parsed.replyID == nil {
                parsed.replyID = value
            }
        case "paragraph", "paragraphs", "para", "p":
            parsed.paragraphNo = parsed.paragraphNo ?? value
        default:
            break
        }
    }

    private static func splitKindNumber(_ value: String) -> (String, Int)? {
        let separators: [Character] = ["-", "_"]
        guard let last = value.last, last.isNumber else {
            return nil
        }
        var end = value.endIndex
        while end > value.startIndex {
            let previous = value.index(before: end)
            if value[previous].isNumber {
                end = previous
            } else {
                break
            }
        }
        let prefix = String(value[value.startIndex..<end])
        let number = String(value[end...])
        guard let parsed = Int(number) else {
            return nil
        }
        let trimmedPrefix = String(prefix.dropLast())
        guard !trimmedPrefix.isEmpty, prefix.last.map(separators.contains) == true else {
            return nil
        }
        let kind = trimmedPrefix.lowercased()
        let known = ["book", "books", "article", "volume", "vol", "chapter", "chap", "dynamic", "feed", "post", "user", "users", "u", "profile", "member", "comment", "comments", "reply", "replies", "paragraph", "para", "p"]
        guard known.contains(kind) else {
            return nil
        }
        return (kind, parsed)
    }

    private static func parseJump(fields: MessageTargetFields) -> JumpResult {
        var result = JumpResult()
        let rawType = normalizedKind(fields.jumpType)
        result.kind = rawType
        let tokens = [fields.jumpTarget, fields.jumpValue]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for token in tokens {
            if let parsed = parseURL(token) {
                if result.bookID == nil { result.bookID = parsed.bookID }
                if result.volumeID == nil { result.volumeID = parsed.volumeID }
                if result.chapterID == nil { result.chapterID = parsed.chapterID }
                if result.dynamicID == nil { result.dynamicID = parsed.dynamicID }
                if result.commentID == nil { result.commentID = parsed.commentID }
                if result.replyID == nil { result.replyID = parsed.replyID }
                if result.userID == nil { result.userID = parsed.userID }
                if result.paragraphNo == nil { result.paragraphNo = parsed.paragraphNo }
                if result.kind == nil { result.kind = normalizedKind(parsed.typeHint) }
                continue
            }
            if let (kind, value) = parseKindValue(token) {
                assign(kind: kind, value: value, to: &result)
                if result.kind == nil {
                    result.kind = kind
                }
                continue
            }
            if let value = Int(token) {
                if let rawType {
                    assign(kind: rawType, value: value, to: &result)
                } else if result.commentID == nil {
                    result.commentID = value
                }
            }
        }

        return result
    }

    private static func parseKindValue(_ token: String) -> (String, Int)? {
        if let colon = token.firstIndex(of: ":") {
            let kind = normalizedKind(String(token[token.startIndex..<colon])) ?? ""
            let valuePart = String(token[token.index(after: colon)...])
            if let value = Int(valuePart) {
                return (kind, value)
            }
            if let parsed = parseURL(valuePart) {
                let value = parsed.bookID ?? parsed.volumeID ?? parsed.chapterID ?? parsed.dynamicID ?? parsed.commentID ?? parsed.userID ?? parsed.paragraphNo
                if let value { return (kind, value) }
            }
        }
        if let (kind, value) = splitKindNumber(token.lowercased()) {
            return (kind, value)
        }
        return nil
    }

    private static func assign(kind: String, value: Int, to result: inout JumpResult) {
        guard value > 0 else {
            return
        }
        switch kind {
        case "book", "books", "article", "work", "book_detail":
            result.bookID = result.bookID ?? value
        case "volume", "vol", "volume_comment":
            result.volumeID = result.volumeID ?? value
        case "chapter", "chap":
            result.chapterID = result.chapterID ?? value
        case "dynamic", "dynamics", "feed", "post":
            result.dynamicID = result.dynamicID ?? value
        case "dynamic_comment", "dynamiccomment":
            result.dynamicID = result.dynamicID ?? value
            result.commentID = result.commentID ?? value
        case "user", "users", "u", "fan", "fans", "follower", "follow", "member", "profile":
            result.userID = result.userID ?? value
        case "comment", "comments", "reply", "replies", "mention", "book_comment", "rating_comment", "rating":
            result.commentID = result.commentID ?? value
        case "paragraph", "paragraphs", "para", "p":
            result.paragraphNo = result.paragraphNo ?? value
        case "paragraph_comment", "paragraphcomment":
            result.chapterID = result.chapterID ?? value
        default:
            break
        }
    }

    private static func normalizedKind(_ raw: String?) -> String? {
        guard let raw else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else {
            return nil
        }
        return trimmed
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")
    }

    private static func contains(_ hint: String?, _ value: String) -> Bool {
        guard let hint else {
            return false
        }
        return hint.contains(value)
    }

    private static func positive(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else {
            return nil
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
