import Foundation

struct ReportReason: Identifiable, Hashable, Sendable {
    let code: String
    let text: String

    var id: String { code }

    init(code: String, text: String) {
        self.code = code
        self.text = text
    }
}

struct ReportReasons: Hashable, Sendable {
    static let defaultPlaceholder = "请具体说明问题（至少10个有效文字）"
    static let defaultMinLength = 10
    static let defaultMaxLength = 200

    let reasons: [ReportReason]
    let supportsBlockUser: Bool
    let reasonTextRequired: Bool
    let reasonTextMinLength: Int
    let reasonTextMaxLength: Int
    let reasonTextPlaceholder: String

    init(
        reasons: [ReportReason],
        supportsBlockUser: Bool = false,
        reasonTextRequired: Bool = true,
        reasonTextMinLength: Int = ReportReasons.defaultMinLength,
        reasonTextMaxLength: Int = ReportReasons.defaultMaxLength,
        reasonTextPlaceholder: String = ReportReasons.defaultPlaceholder
    ) {
        self.reasons = reasons
        self.supportsBlockUser = supportsBlockUser
        self.reasonTextRequired = reasonTextRequired
        self.reasonTextMinLength = reasonTextMinLength
        self.reasonTextMaxLength = reasonTextMaxLength
        self.reasonTextPlaceholder = reasonTextPlaceholder
    }

    func effectiveTextLength(_ text: String) -> Int {
        var count = 0
        for scalar in text.unicodeScalars {
            if CharacterSet.whitespacesAndNewlines.contains(scalar) { continue }
            if CharacterSet.punctuationCharacters.contains(scalar) { continue }
            if CharacterSet.symbols.contains(scalar) { continue }
            count += 1
        }
        return count
    }

    func validationMessage(reasonCode: String?, reasonText: String) -> String? {
        guard let reasonCode, reasons.contains(where: { $0.code == reasonCode }) else {
            return "请选择举报原因"
        }
        if reasonTextMaxLength > 0, reasonText.count > reasonTextMaxLength {
            return "说明最多 \(reasonTextMaxLength) 字"
        }
        let trimmed = reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        if reasonTextRequired, effectiveTextLength(trimmed) < reasonTextMinLength {
            return "请至少填写 \(reasonTextMinLength) 个字的问题说明"
        }
        return nil
    }
}

struct ReportTargetFields: Hashable, Sendable {
    let targetType: String
    let targetID: Int
    let parentID: Int
    let bookID: Int
    let volumeID: Int
    let chapterID: Int
    let dynamicID: Int
    let contentSnapshot: String
}

enum ReportTarget: Hashable, Sendable {
    case book(bookID: Int, contentSnapshot: String? = nil)
    case bookComment(
        bookID: Int,
        volumeID: Int = 0,
        commentID: Int,
        parentID: Int = 0,
        contentSnapshot: String? = nil
    )
    case ratingComment(
        bookID: Int,
        commentID: Int,
        parentID: Int = 0,
        contentSnapshot: String? = nil
    )
    case paragraphComment(
        bookID: Int,
        chapterID: Int,
        volumeID: Int = 0,
        commentID: Int,
        parentID: Int = 0,
        contentSnapshot: String? = nil
    )
    case dynamic(dynamicID: Int, contentSnapshot: String? = nil)
    case dynamicComment(
        dynamicID: Int,
        commentID: Int,
        parentID: Int = 0,
        contentSnapshot: String? = nil
    )
    case user(uid: Int)

    var fields: ReportTargetFields {
        switch self {
        case .book(let bookID, let contentSnapshot):
            return ReportTargetFields(
                targetType: "book",
                targetID: max(bookID, 0),
                parentID: 0,
                bookID: max(bookID, 0),
                volumeID: 0,
                chapterID: 0,
                dynamicID: 0,
                contentSnapshot: contentSnapshot ?? ""
            )
        case .bookComment(let bookID, let volumeID, let commentID, let parentID, let contentSnapshot):
            return ReportTargetFields(
                targetType: "book_comment",
                targetID: max(commentID, 0),
                parentID: max(parentID, 0),
                bookID: max(bookID, 0),
                volumeID: max(volumeID, 0),
                chapterID: 0,
                dynamicID: 0,
                contentSnapshot: contentSnapshot ?? ""
            )
        case .ratingComment(let bookID, let commentID, let parentID, let contentSnapshot):
            return ReportTargetFields(
                targetType: "rating_comment",
                targetID: max(commentID, 0),
                parentID: max(parentID, 0),
                bookID: max(bookID, 0),
                volumeID: 0,
                chapterID: 0,
                dynamicID: 0,
                contentSnapshot: contentSnapshot ?? ""
            )
        case .paragraphComment(let bookID, let chapterID, let volumeID, let commentID, let parentID, let contentSnapshot):
            return ReportTargetFields(
                targetType: "paragraph_comment",
                targetID: max(commentID, 0),
                parentID: max(parentID, 0),
                bookID: max(bookID, 0),
                volumeID: max(volumeID, 0),
                chapterID: max(chapterID, 0),
                dynamicID: 0,
                contentSnapshot: contentSnapshot ?? ""
            )
        case .dynamic(let dynamicID, let contentSnapshot):
            return ReportTargetFields(
                targetType: "dynamic",
                targetID: max(dynamicID, 0),
                parentID: 0,
                bookID: 0,
                volumeID: 0,
                chapterID: 0,
                dynamicID: max(dynamicID, 0),
                contentSnapshot: contentSnapshot ?? ""
            )
        case .dynamicComment(let dynamicID, let commentID, let parentID, let contentSnapshot):
            return ReportTargetFields(
                targetType: "dynamic_comment",
                targetID: max(commentID, 0),
                parentID: max(parentID, 0),
                bookID: 0,
                volumeID: 0,
                chapterID: 0,
                dynamicID: max(dynamicID, 0),
                contentSnapshot: contentSnapshot ?? ""
            )
        case .user(let uid):
            return ReportTargetFields(
                targetType: "user",
                targetID: max(uid, 0),
                parentID: 0,
                bookID: 0,
                volumeID: 0,
                chapterID: 0,
                dynamicID: 0,
                contentSnapshot: ""
            )
        }
    }
}

extension ReportTarget: Identifiable {
    var id: String {
        let fields = fields
        return "\(fields.targetType)-\(fields.targetID)-\(fields.parentID)-\(fields.bookID)-\(fields.volumeID)-\(fields.chapterID)-\(fields.dynamicID)"
    }
}

struct ReportDraftSnapshot: Hashable, Sendable {
    var selectedReasonCode: String?
    var reasonText: String
    var blockUser: Bool

    init(selectedReasonCode: String? = nil, reasonText: String = "", blockUser: Bool = false) {
        self.selectedReasonCode = selectedReasonCode
        self.reasonText = reasonText
        self.blockUser = blockUser
    }
}

struct ReportDraft: Hashable, Sendable {
    let target: ReportTarget
    let reasonCode: String
    let reasonText: String
    let blockUser: Bool

    init(
        target: ReportTarget,
        reasonCode: String,
        reasonText: String,
        blockUser: Bool = false
    ) {
        self.target = target
        self.reasonCode = reasonCode
        self.reasonText = reasonText
        self.blockUser = blockUser
    }
}
