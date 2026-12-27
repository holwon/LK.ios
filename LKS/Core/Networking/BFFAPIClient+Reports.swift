import Foundation

extension BFFAPIClient {
    func reportReasons() async throws -> ReportReasons {
        let data = try await perform(path: "/api/bff/report-reasons-v1", body: [:], retryable: true)
        let dto = try decode(ReportReasonsDTO.self, from: data)
        return ReportMappers.reasons(dto)
    }

    func submitReport(_ draft: ReportDraft) async throws {
        let fields = draft.target.fields
        var body: [String: Any] = [
            "target_type": fields.targetType,
            "target_id": fields.targetID,
            "parent_id": fields.parentID,
            "book_id": fields.bookID,
            "volume_id": fields.volumeID,
            "chapter_id": fields.chapterID,
            "dynamic_id": fields.dynamicID,
            "reason_code": draft.reasonCode,
            "reason_text": draft.reasonText,
            "content_snapshot": fields.contentSnapshot,
            "block_user": draft.blockUser ? 1 : 0
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(path: "/api/bff/submit-report-v1", body: body, retryable: false)
    }
}
