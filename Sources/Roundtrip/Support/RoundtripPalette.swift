import AppKit
import SwiftUI

enum RoundtripPalette {
    static let sidebar = dynamic("#F5F5F4", "#2A2A2A")
    static let content = dynamic("#FFFFFF", "#1E1E1E")
    static let control = dynamic("#0000000D", "#FFFFFF14")
    static let selected = dynamic("#FFFFFF", "#5A5A5A")
    static let textPrimary = dynamic("#1D1D1F", "#F2F2F2")
    static let textSecondary = dynamic("#6E6E73", "#A0A0A5")
    static let textTertiary = dynamic("#9B9BA0", "#6C6C70")
    static let accent = dynamic("#007AFF", "#0A84FF")
    static let chartBar = accent
    static let chartBarDim = dynamic("#007AFF33", "#0A84FF33")
    static let green = dynamic("#28A745", "#30D158")
    static let red = dynamic("#D70015", "#FF453A")
    static let separator = dynamic("#0000001A", "#FFFFFF1A")

    private static func dynamic(_ lightHex: String, _ darkHex: String) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark ? parse(darkHex) : parse(lightHex)
        })
    }

    private static func parse(_ hex: String) -> NSColor {
        let value = hex.replacingOccurrences(of: "#", with: "")
        var int: UInt64 = 0
        Scanner(string: value).scanHexInt64(&int)
        let count = value.count
        if count == 6 {
            let red = CGFloat((int >> 16) & 0xFF) / 255
            let green = CGFloat((int >> 8) & 0xFF) / 255
            let blue = CGFloat(int & 0xFF) / 255
            return NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
        }
        let red = CGFloat((int >> 24) & 0xFF) / 255
        let green = CGFloat((int >> 16) & 0xFF) / 255
        let blue = CGFloat((int >> 8) & 0xFF) / 255
        let alpha = CGFloat(int & 0xFF) / 255
        return NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}
