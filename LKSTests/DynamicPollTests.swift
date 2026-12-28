import Foundation
import Testing
@testable import LKS

struct DynamicPollTests {
    @Test func draftValidationChecksTitleOptionsAndDeadline() {
        let now = Date()
        let valid = DynamicPollDraft(
            title: "选哪个？",
            description: "",
            deadline: now.addingTimeInterval(3600),
            options: [
                DynamicPollOptionDraft(id: "1", text: "甲"),
                DynamicPollOptionDraft(id: "2", text: "乙")
            ]
        )
        #expect(valid.validationError == nil)
        #expect(valid.maxChoices == 1)

        let missingTitle = DynamicPollDraft(
            title: "  ",
            deadline: now.addingTimeInterval(3600),
            options: valid.options
        )
        #expect(missingTitle.validationError == "请填写投票标题")

        let tooFew = DynamicPollDraft(
            title: "标题",
            deadline: now.addingTimeInterval(3600),
            options: [DynamicPollOptionDraft(id: "1", text: "甲")]
        )
        #expect(tooFew.validationError?.contains("至少需要 2 个有效选项") == true)

        let tooLong = DynamicPollDraft(
            title: String(repeating: "标", count: 33),
            deadline: now.addingTimeInterval(3600),
            options: valid.options
        )
        #expect(tooLong.validationError?.contains("32") == true)
    }

    @Test func encodedJSONCarriesPollFields() throws {
        let deadline = Date(timeIntervalSince1970: 1_800_000_000)
        let draft = DynamicPollDraft(
            title: "标题",
            description: "说明",
            deadline: deadline,
            allowsMultiple: true,
            options: [
                DynamicPollOptionDraft(id: "a", text: "选项一", imageURL: URL(string: "https://example.com/a.png")),
                DynamicPollOptionDraft(id: "b", text: "选项二")
            ]
        )
        let data = try #require(draft.encodedJSON.data(using: .utf8))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["title"] as? String == "标题")
        #expect(json["description"] as? String == "说明")
        #expect(json["allow_multiple"] as? Bool == true)
        #expect(json["max_choices"] as? Int == 2)
        let options = try #require(json["options"] as? [[String: Any]])
        #expect(options.count == 2)
        #expect(options[0]["image_url"] as? String == "https://example.com/a.png")
    }

    @Test func applyingSelectionUpdatesVotesAndReadOnlyState() {
        let poll = DynamicPoll(
            id: "p1",
            title: "投票",
            allowsMultiple: false,
            options: [
                DynamicPollOption(id: "a", text: "甲", voteCount: 1),
                DynamicPollOption(id: "b", text: "乙", voteCount: 1)
            ]
        )
        let updated = poll.applyingSubmittedSelection(["a"])
        #expect(updated.voted == true)
        #expect(updated.participantCount == 1)
        #expect(updated.selectedOptionIDs == ["a"])
        #expect(updated.options[0].voteCount == 2)
        #expect(updated.percent(for: updated.options[0]) == 66.66666666666666)
    }

    @Test func pollEndedUsesDeadline() {
        let poll = DynamicPoll(
            id: "p2",
            title: "到期",
            deadlineAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        #expect(poll.isEnded(now: Date(timeIntervalSince1970: 1_700_000_100)))
        #expect(!poll.isEnded(now: Date(timeIntervalSince1970: 1_699_999_900)))
    }
}
