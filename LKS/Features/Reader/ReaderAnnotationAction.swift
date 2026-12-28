import UIKit

enum ReaderAnnotationAction: Sendable {
    case highlight
    case note
    case dictionary
    case shareExcerpt
}

struct AnnotationHighlight: Equatable, Sendable {
    let id: UUID
    let range: NSRange
    let color: UIColor
}
