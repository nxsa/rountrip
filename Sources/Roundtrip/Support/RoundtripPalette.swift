import AppKit
import SwiftUI

enum RoundtripPalette {
    static let textPrimary = Color(nsColor: .labelColor)
    static let textSecondary = Color(nsColor: .secondaryLabelColor)
    static let textTertiary = Color(nsColor: .secondaryLabelColor)
    static let separator = Color(nsColor: .separatorColor)
    static let control = Color(nsColor: .quaternaryLabelColor)
    static let accent = Color.accentColor

    // Traffic series stay identifiable when the system accent changes.
    static let chartBar = Color(nsColor: .systemBlue)
    static let chartBarDim = accent.opacity(0.18)
    static let chartBarMuted = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(srgbRed: 0.36, green: 0.53, blue: 0.72, alpha: 1)
        }
        return NSColor(srgbRed: 0.33, green: 0.53, blue: 0.73, alpha: 1)
    })
    static let green = Color(nsColor: .systemGreen)
}
