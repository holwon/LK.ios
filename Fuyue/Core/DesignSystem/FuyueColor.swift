import SwiftUI
import UIKit

enum FuyueColor {
    static let primary = dynamic(light: 0x1A73E8, dark: 0x8AB4F8)
    static let onPrimary = dynamic(light: 0xFFFFFF, dark: 0x202124)
    static let primaryContainer = dynamic(light: 0xE8F0FE, dark: 0x1A3A5C)

    static let surface = dynamic(light: 0xFFFFFF, dark: 0x121212)
    static let surfaceContainer = dynamic(light: 0xF1F3F4, dark: 0x2A2A2A)
    static let onSurface = dynamic(light: 0x202124, dark: 0xE8EAED)
    static let onSurfaceVariant = dynamic(light: 0x5F6368, dark: 0x9AA0A6)
    static let outline = dynamic(light: 0xDADCE0, dark: 0x3C4043)
    static let outlineVariant = dynamic(light: 0xE8EAED, dark: 0x2A2A2A)

    static let star = dynamic(light: 0xF9AB00, dark: 0xFDD663)
    static let error = dynamic(light: 0xD93025, dark: 0xF28B82)
    static let skeleton = dynamic(light: 0xE8EAED, dark: 0x2A2A2A)
    static let coverPlaceholder = dynamic(light: 0xF1F3F4, dark: 0x2A2A2A)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1
        )
    }
}
