import Foundation
import Testing
@testable import LKS

@MainActor
struct AnnotationTests {
    private func makeDocument(
        paragraphs: [String],
        bodyVersion: Int = 1
    ) -> ChapterDocument {
        ChapterDocument(
            id: 1,
            bookID: 1,
            volumeID: 1,
            title: "第一章",
            chapterNo: 1,
            bodyVersion: bodyVersion,
            blocks: paragraphs.enumerated().map { index, text in
                .paragraph(
                    ParagraphBlock(
                        number: index + 1,
                        text: text,
                        indentEm: 0,
                        spacingBefore: 0,
                        spacingAfter: 0,
                        anchorRange: nil,
                        paragraphHash: "hash-\\(index + 1)"
                    )
                )
            },
            anchor: nil,
            anchorQuality: .none
        )
    }

    private func makeAnnotation(
        quote: String = "这是摘录",
        bodyVersion: Int = 1,
        paragraphNo: Int = 1,
        anchorStart: Int = 0,
        anchorEnd: Int = 4,
        paragraphHash: String? = "hash-1"
    ) -> Annotation {
        Annotation(
            bookID: 1,
            chapterID: 1,
            chapterTitle: "第一章",
            bodyVersion: bodyVersion,
            paragraphNo: paragraphNo,
            paragraphHash: paragraphHash,
            anchorCoordinate: "reading-text-v1",
            anchorStart: anchorStart,
            anchorEnd: anchorEnd,
            paragraphStartUTF16: 0,
            paragraphEndUTF16: 20,
            quote: quote,
            note: "想法",
            color: .yellow,
            createdAt: .now
        )
    }

    @Test func resolvesExactAnchorWithMatchingBodyVersion() {
        let document = makeDocument(paragraphs: ["这是摘录的内容。"])
        let annotation = makeAnnotation(quote: "这是摘录", anchorStart: 0, anchorEnd: 4)
        let result = AnnotationAnchorResolver.resolve(annotation, in: document)
        #expect(result.orphaned == false)
        #expect(result.start == 0)
        #expect(result.end == 4)
    }

    @Test func fallsBackToQuoteMatchAfterBodyVersionChange() {
        let document = makeDocument(paragraphs: ["前文新增。这是摘录的内容。", "这是摘录"], bodyVersion: 2)
        let annotation = makeAnnotation(quote: "这是摘录", bodyVersion: 1, anchorStart: 0, anchorEnd: 4)
        let result = AnnotationAnchorResolver.resolve(annotation, in: document)
        #expect(result.orphaned == false)
        #expect(result.start == 5)
        #expect(result.end == 9)
    }

    @Test func marksOrphanedWhenQuoteNotFound() {
        let document = makeDocument(paragraphs: ["完全不同的正文。"], bodyVersion: 3)
        let annotation = makeAnnotation(quote: "已经删除的句子", bodyVersion: 1)
        let result = AnnotationAnchorResolver.resolve(annotation, in: document)
        #expect(result.orphaned == true)
    }

    @Test func storeIsolatesScopesAndSortsAnnotations() async throws {
        let first = FileManager.default.temporaryDirectory.appendingPathComponent("annotations-a-\(UUID().uuidString)", isDirectory: true)
        let second = FileManager.default.temporaryDirectory.appendingPathComponent("annotations-b-\(UUID().uuidString)", isDirectory: true)
        let storeA = AnnotationStore(directory: first)
        let storeB = AnnotationStore(directory: second)
        let later = makeAnnotation(quote: "后一处", anchorStart: 4, anchorEnd: 7)
        let earlier = makeAnnotation(quote: "前一处", anchorStart: 0, anchorEnd: 3)
        try await storeA.save(later)
        try await storeB.save(makeAnnotation(quote: "另一个账号"))
        try await storeA.save(earlier)

        let recordsA = try await storeA.annotations(bookID: 1)
        #expect(recordsA.count == 2)
        #expect(recordsA[0].quote == "前一处")
        #expect(try await storeB.all().count == 1)
        try await storeA.remove(id: later.id)
        #expect(try await storeA.all().count == 1)
    }

    @Test func markdownExportGroupsByBookAndChapter() {
        let first = Annotation(
            bookID: 1,
            chapterID: 2,
            chapterTitle: "第二章",
            bodyVersion: 1,
            paragraphNo: 1,
            paragraphHash: nil,
            anchorStart: 0,
            anchorEnd: 4,
            quote: "第二条摘录",
            note: "笔记二",
            createdAt: .now
        )
        let second = Annotation(
            bookID: 1,
            chapterID: 1,
            chapterTitle: "第一章",
            bodyVersion: 1,
            paragraphNo: 1,
            paragraphHash: nil,
            anchorStart: 0,
            anchorEnd: 4,
            quote: "第一条摘录",
            createdAt: .now
        )
        let output = AnnotationMarkdownExporter.export([first, second], bookTitle: "测试书")
        #expect(output.hasPrefix("# 测试书"))
        #expect(output.contains("## 第一章"))
        #expect(output.contains("> 第一条摘录"))
        #expect(output.contains("笔记二"))
        #expect(output.range(of: "## 第一章")!.lowerBound < output.range(of: "## 第二章")!.lowerBound)
    }
}
