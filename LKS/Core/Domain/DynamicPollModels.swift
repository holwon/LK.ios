import Foundation

struct DynamicPollOption: Identifiable, Hashable, Sendable {
    let id: String
    let text: String
    let imageURL: URL?
    let voteCount: Int
    let percent: Double?
    let selected: Bool

    init(
        id: String,
        text: String,
        imageURL: URL? = nil,
        voteCount: Int = 0,
        percent: Double? = nil,
        selected: Bool = false
    ) {
        self.id = id
        self.text = text
        self.imageURL = imageURL
        self.voteCount = voteCount
        self.percent = percent
        self.selected = selected
    }

    var resolvedPercent: Double? {
        if let percent {
            return percent
        }
        return nil
    }
}

struct DynamicPoll: Hashable, Sendable, Identifiable {
    var id: String
    let title: String
    let description: String
    let deadlineAt: Date?
    let participantCount: Int
    let ended: Bool
    let voted: Bool
    let allowsMultiple: Bool
    let maxChoices: Int
    let selectedOptionIDs: Set<String>
    let options: [DynamicPollOption]

    init(
        id: String,
        title: String,
        description: String = "",
        deadlineAt: Date? = nil,
        participantCount: Int = 0,
        ended: Bool = false,
        voted: Bool = false,
        allowsMultiple: Bool = false,
        maxChoices: Int = 1,
        selectedOptionIDs: Set<String> = [],
        options: [DynamicPollOption] = []
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.deadlineAt = deadlineAt
        self.participantCount = participantCount
        self.ended = ended
        self.voted = voted
        self.allowsMultiple = allowsMultiple
        self.maxChoices = maxChoices
        self.selectedOptionIDs = selectedOptionIDs
        self.options = options
    }

    func isEnded(now: Date) -> Bool {
        if ended {
            return true
        }
        guard let deadlineAt else {
            return false
        }
        return deadlineAt <= now
    }

    var totalVotes: Int {
        options.reduce(0) { $0 + $1.voteCount }
    }

    func percent(for option: DynamicPollOption) -> Double? {
        if let value = option.percent {
            return value
        }
        let total = totalVotes
        guard total > 0 else {
            return nil
        }
        return Double(option.voteCount) / Double(total) * 100
    }

    func withSelection(_ selection: Set<String>) -> DynamicPoll {
        let bounded: Set<String> = allowsMultiple ? selection : Array(selection).prefix(1).reduce(into: []) { $0.insert($1) }
        return DynamicPoll(
            id: id,
            title: title,
            description: description,
            deadlineAt: deadlineAt,
            participantCount: participantCount,
            ended: ended,
            voted: voted,
            allowsMultiple: allowsMultiple,
            maxChoices: maxChoices,
            selectedOptionIDs: bounded,
            options: options.map { option in
                DynamicPollOption(
                    id: option.id,
                    text: option.text,
                    imageURL: option.imageURL,
                    voteCount: option.voteCount,
                    percent: option.percent,
                    selected: bounded.contains(option.id)
                )
            }
        )
    }

    func withOptions(_ newOptions: [DynamicPollOption], participantCount: Int? = nil, voted: Bool? = nil) -> DynamicPoll {
        DynamicPoll(
            id: id,
            title: title,
            description: description,
            deadlineAt: deadlineAt,
            participantCount: participantCount ?? self.participantCount,
            ended: ended,
            voted: voted ?? self.voted,
            allowsMultiple: allowsMultiple,
            maxChoices: maxChoices,
            selectedOptionIDs: selectedOptionIDs,
            options: newOptions
        )
    }
}

struct DynamicPollOptionDraft: Hashable, Sendable {
    let id: String
    let text: String
    let imageURL: URL?

    init(id: String, text: String, imageURL: URL? = nil) {
        self.id = id
        self.text = text
        self.imageURL = imageURL
    }
}

struct DynamicPollDraft: Hashable, Sendable {
    static let titleLimit = 32
    static let descriptionLimit = 80
    static let optionLimitClosedRange = 2...6
    static let optionTextLimit = 20
    static let minimumDeadlineOffset: TimeInterval = 30 * 60

    let title: String
    let description: String
    let deadline: Date
    let allowsMultiple: Bool
    let options: [DynamicPollOptionDraft]

    init(
        title: String,
        description: String = "",
        deadline: Date,
        allowsMultiple: Bool = false,
        options: [DynamicPollOptionDraft]
    ) {
        self.title = title
        self.description = description
        self.deadline = deadline
        self.allowsMultiple = allowsMultiple
        self.options = options
    }

    var maxChoices: Int {
        allowsMultiple ? options.count : 1
    }

    var encodedJSON: String {
        let payload: [String: Any] = [
            "title": title,
            "description": description,
            "deadline_at": Self.dateFormatter.string(from: deadline),
            "allow_multiple": allowsMultiple,
            "max_choices": maxChoices,
            "options": options.map { option in
                var item: [String: Any] = [
                    "id": option.id,
                    "text": option.text
                ]
                if let imageURL = option.imageURL {
                    item["image_url"] = imageURL.absoluteString
                    item["image"] = imageURL.absoluteString
                }
                return item
            }
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8)
        else {
            return "{}"
        }
        return json
    }

    var validationError: String? {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.isEmpty {
            return "请填写投票标题"
        }
        if trimmedTitle.count > Self.titleLimit {
            return "投票标题不能超过 \(Self.titleLimit) 字"
        }
        if description.count > Self.descriptionLimit {
            return "投票说明不能超过 \(Self.descriptionLimit) 字"
        }
        let validOptions = options.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if validOptions.count < Self.optionLimitClosedRange.lowerBound {
            return "至少需要 \(Self.optionLimitClosedRange.lowerBound) 个有效选项"
        }
        if options.count > Self.optionLimitClosedRange.upperBound {
            return "最多只能有 \(Self.optionLimitClosedRange.upperBound) 个选项"
        }
        for option in options {
            if option.text.count > Self.optionTextLimit {
                return "选项文字不能超过 \(Self.optionTextLimit) 字"
            }
        }
        return nil
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()
}

struct QuoteDynamic: Hashable, Sendable {
    let id: String
    let authorName: String
    let eventText: String
    let title: String
    let summary: String
    let unavailable: Bool

    init(
        id: String,
        authorName: String = "",
        eventText: String = "",
        title: String = "",
        summary: String = "",
        unavailable: Bool = false
    ) {
        self.id = id
        self.authorName = authorName
        self.eventText = eventText
        self.title = title
        self.summary = summary
        self.unavailable = unavailable
    }

    var displayText: String {
        if unavailable {
            return "原动态不可见"
        }
        if !summary.isEmpty {
            return summary
        }
        if !title.isEmpty {
            return title
        }
        return eventText
    }
}

struct RepostDraft: Hashable, Sendable {
    static let contentLimit = 300

    let quoteDynamicID: Int
    let content: String
    let topicTags: [String]
    let requestID: String

    init(quoteDynamicID: Int, content: String = "", topicTags: [String] = [], requestID: String) {
        self.quoteDynamicID = quoteDynamicID
        self.content = content
        self.topicTags = topicTags
        self.requestID = requestID
    }

    var validationError: String? {
        if content.count > Self.contentLimit {
            return "附言不能超过 \(Self.contentLimit) 字"
        }
        return nil
    }
}

struct RepostResult: Hashable, Sendable {
    let dynamicID: Int?
    let quoteDynamicID: Int?
    let noop: Bool
    let item: DynamicItem?

    init(dynamicID: Int? = nil, quoteDynamicID: Int? = nil, noop: Bool = false, item: DynamicItem? = nil) {
        self.dynamicID = dynamicID
        self.quoteDynamicID = quoteDynamicID
        self.noop = noop
        self.item = item
    }

    var didCreate: Bool {
        !noop && (dynamicID ?? item?.id ?? 0) > 0
    }
}

extension DynamicPoll {
    func applyingSubmittedSelection(_ selection: Set<String>) -> DynamicPoll {
        let bounded = allowsMultiple ? selection : Set(selection.prefix(1))
        let updatedOptions = options.map { option in
            DynamicPollOption(
                id: option.id,
                text: option.text,
                imageURL: option.imageURL,
                voteCount: option.voteCount + (bounded.contains(option.id) ? 1 : 0),
                percent: option.percent,
                selected: bounded.contains(option.id)
            )
        }
        let total = updatedOptions.reduce(0) { $0 + $1.voteCount }
        let normalized = updatedOptions.map { option in
            DynamicPollOption(
                id: option.id,
                text: option.text,
                imageURL: option.imageURL,
                voteCount: option.voteCount,
                percent: total > 0 ? Double(option.voteCount) / Double(total) * 100 : option.percent,
                selected: option.selected
            )
        }
        return DynamicPoll(
            id: id,
            title: title,
            description: description,
            deadlineAt: deadlineAt,
            participantCount: participantCount + (voted ? 0 : 1),
            ended: ended,
            voted: true,
            allowsMultiple: allowsMultiple,
            maxChoices: maxChoices,
            selectedOptionIDs: bounded,
            options: normalized
        )
    }
}
