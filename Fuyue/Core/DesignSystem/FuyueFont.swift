import SwiftUI

enum FuyueFont {
    static let pageTitle = Font.custom("Songti SC", size: 34, relativeTo: .largeTitle).weight(.bold)
    static let sectionTitle = Font.custom("Songti SC", size: 22, relativeTo: .title3).weight(.semibold)
    static let bookTitle = Font.custom("Songti SC", size: 16, relativeTo: .headline).weight(.medium)
    static let bookTitleLarge = Font.custom("Songti SC", size: 28, relativeTo: .title).weight(.bold)
    static let chapterTitle = Font.custom("Songti SC", size: 15, relativeTo: .subheadline)
    static let author = Font.subheadline
    static let rankNumber = Font.custom("Songti SC", size: 24, relativeTo: .title2).weight(.bold)
}
