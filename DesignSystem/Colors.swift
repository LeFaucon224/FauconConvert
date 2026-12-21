import SwiftUI

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

enum FCColor {
    static let blue = Color(hex: 0x1F5FD6)
    static let blueLight = Color(hex: 0xE6EEFC)
    static let text = Color(hex: 0x1B1F27)
    static let textSecondary = Color(hex: 0x5C6473)
    static let centerBackground = Color(hex: 0xFFFFFF)
    static let menuBackground = Color(hex: 0xEFF2F6)
    static let settingsBackground = Color(hex: 0xF8F9FB)
    static let border = Color(hex: 0xE1E6ED)
    static let fieldBorder = Color(hex: 0xC9D0DB)
    static let success = Color(hex: 0x1B7340)
    static let error = Color(hex: 0xB3261E)
}

enum FCRadius {
    static let card: CGFloat = 10
    static let button: CGFloat = 8
}

enum FCFont {
    static let title = Font.system(size: 20, weight: .bold)
    static let subtitle = Font.system(size: 15, weight: .regular)
    static let body = Font.system(size: 14, weight: .regular)
    static let detail = Font.system(size: 13, weight: .regular)
    static let label = Font.system(size: 12, weight: .regular)
}
