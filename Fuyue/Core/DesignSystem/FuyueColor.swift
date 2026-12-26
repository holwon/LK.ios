import SwiftUI
import UIKit

enum FuyueColor {
    static let accent = Color(red: 26.0 / 255.0, green: 115.0 / 255.0, blue: 232.0 / 255.0)
    static let seal = Color(red: 178.0 / 255.0, green: 58.0 / 255.0, blue: 42.0 / 255.0)

    static let background = dynamic(light: 0xF5F6F2, dark: 0x121311)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1B1C1A)
    static let groupedBackground = dynamic(light: 0xECEEE8, dark: 0x232420)
    static let ink = dynamic(light: 0x1B1A17, dark: 0xF3F0E8)
    static let secondaryInk = dynamic(light: 0x6B6A65, dark: 0xA8A49A)
    static let hairline = dynamic(light: 0xE2DED4, dark: 0x2E2F2C)
    static let skeleton = dynamic(light: 0xE9E4D8, dark: 0x2A2B28)
    static let coverPlaceholder = dynamic(light: 0xE7E2D8, dark: 0x2A2B28)
    static let chipFill = dynamic(light: 0xEEEAE0, dark: 0x2A2B28)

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
