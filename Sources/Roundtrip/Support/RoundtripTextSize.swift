import AppKit
import SwiftUI

enum RoundtripTextSize: String {
    case standard
    case large

    static let preferenceKey = "textSize"

    var scale: CGFloat {
        self == .large ? 1.25 : 1
    }
}

private struct RoundtripTextSizeKey: EnvironmentKey {
    static let defaultValue = RoundtripTextSize.standard
}

extension EnvironmentValues {
    var roundtripTextSize: RoundtripTextSize {
        get { self[RoundtripTextSizeKey.self] }
        set { self[RoundtripTextSizeKey.self] = newValue }
    }
}

extension View {
    func roundtripFont(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> some View {
        modifier(RoundtripFont(style: style, weight: weight))
    }
}

private struct RoundtripFont: ViewModifier {
    @Environment(\.roundtripTextSize) private var textSize
    let style: Font.TextStyle
    let weight: Font.Weight?

    func body(content: Content) -> some View {
        content.font(font)
    }

    private var font: Font {
        if textSize == .standard {
            let font = Font.system(style)
            return weight.map { font.weight($0) } ?? font
        }

        let size = NSFont.preferredFont(forTextStyle: appKitStyle, options: [:]).pointSize
        let largeWeight = weight ?? (style == .headline ? .semibold : .regular)
        return .system(size: size * textSize.scale, weight: largeWeight)
    }

    private var appKitStyle: NSFont.TextStyle {
        switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}
