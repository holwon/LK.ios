import XCTest
@testable import Fuyue

final class SearchResilienceTests: XCTestCase {
    func testSearchResponseWithNumericTagsAndAuthorName() throws {
        let json = """
        {"list":[{"book_id":1,"title":"86","author_name":1228669609,"tags":["青春",86,{"name":"文库"}]}]}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let dto = try decoder.decode(BookListDTO.self, from: Data(json.utf8))
        let book = BFFMappers.book(try XCTUnwrap(dto.list?.first))
        XCTAssertEqual(book.title, "86")
        XCTAssertEqual(book.tags, ["青春", "86", "文库"])
        XCTAssertEqual(book.authorName, "1228669609")
    }
}
