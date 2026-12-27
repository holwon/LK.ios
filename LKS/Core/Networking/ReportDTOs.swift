import Foundation

struct FlexibleInt: Decodable, Sendable {
    let value: Int?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = nil
        } else if let intValue = try? container.decode(Int.self) {
            value = intValue
        } else if let doubleValue = try? container.decode(Double.self) {
            value = Int(doubleValue)
        } else if let stringValue = try? container.decode(String.self) {
            value = Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        } else {
            value = nil
        }
    }
}

struct ReportReasonDTO: Decodable, Sendable {
    let code: FlexibleString?
    let text: FlexibleString?
    let reason: FlexibleString?
    let label: FlexibleString?
}

struct ReportReasonsDTO: Decodable, Sendable {
    let list: [ReportReasonDTO]?
    let items: [ReportReasonDTO]?
    let supportsBlockUser: FlexibleBool?
    let reasonTextRequired: FlexibleBool?
    let reasonTextMinLength: FlexibleInt?
    let reasonTextMaxLength: FlexibleInt?
    let reasonTextPlaceholder: String?
}

enum ReportMappers {
    static func reasons(_ dto: ReportReasonsDTO) -> ReportReasons {
        let rawItems = dto.list ?? dto.items ?? []
        var seen = Set<String>()
        var reasons: [ReportReason] = []
        for item in rawItems {
            let code = (item.code?.value ?? item.reason?.value ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let text = (item.text?.value ?? item.label?.value ?? item.reason?.value ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !code.isEmpty, !text.isEmpty, seen.insert(code).inserted else {
                continue
            }
            reasons.append(ReportReason(code: code, text: text))
        }

        let minLength = positiveLength(dto.reasonTextMinLength?.value, fallback: ReportReasons.defaultMinLength)
        let maxLength = max(
            positiveLength(dto.reasonTextMaxLength?.value, fallback: ReportReasons.defaultMaxLength),
            minLength
        )
        return ReportReasons(
            reasons: reasons,
            supportsBlockUser: dto.supportsBlockUser?.value ?? false,
            reasonTextRequired: dto.reasonTextRequired?.value ?? true,
            reasonTextMinLength: minLength,
            reasonTextMaxLength: maxLength,
            reasonTextPlaceholder: dto.reasonTextPlaceholder ?? ReportReasons.defaultPlaceholder
        )
    }

    private static func positiveLength(_ value: Int?, fallback: Int) -> Int {
        guard let value, value > 0 else {
            return fallback
        }
        return value
    }
}
