import AppKit
import RoundtripCore
import SwiftUI

enum RoundtripMotion {
    static func easeOut(_ duration: Double) -> Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: duration)
    }

    static let hover = easeOut(0.12)
    static let press = easeOut(0.10)
    static let inspection = easeOut(0.125)
    static let crossfade = easeOut(0.15)
    static let notice = easeOut(0.18)
    static let navigation = easeOut(0.20)
    static let period = Animation.timingCurve(0.77, 0, 0.175, 1, duration: 0.24)

    @MainActor static var keyboardEvent: Bool {
        NSApp?.currentEvent?.type == .keyDown
    }
}

// Advance only from a date control. Clock rollover and sampling never change this value.
struct DateChange: Equatable {
    private(set) var revision = 0
    private(set) var crossfade = false

    mutating func select(from old: UsageSelection, to new: UsageSelection, now: Date, calendar: Calendar) {
        guard old != new else { return }
        revision &+= 1
        crossfade = old.unit != new.unit ||
            slotCount(old, now: now, calendar: calendar) != slotCount(new, now: now, calendar: calendar)
    }

    private func slotCount(_ selection: UsageSelection, now: Date, calendar: Calendar) -> Int? {
        let interval = selection.interval(at: now, calendar: calendar)
        let component: Calendar.Component = selection.unit == .day ? .hour : .day
        return calendar.dateComponents([component], from: interval.start, to: interval.end).value(for: component)
    }
}

private struct DateChangeKey: EnvironmentKey {
    static let defaultValue = DateChange()
}

extension EnvironmentValues {
    var dateChange: DateChange {
        get { self[DateChangeKey.self] }
        set { self[DateChangeKey.self] = newValue }
    }
}

struct FeedbackButtonStyle: ButtonStyle {
    var radius: CGFloat = 7

    func makeBody(configuration: Configuration) -> some View {
        FeedbackLabel(configuration: configuration, radius: radius)
    }

    private struct FeedbackLabel: View {
        let configuration: ButtonStyle.Configuration
        let radius: CGFloat
        @Environment(\.isFocused) private var focused
        @Environment(\.isEnabled) private var enabled
        @Environment(\.accessibilityReduceMotion) private var reduced
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            let pressed = configuration.isPressed && enabled
            configuration.label
                .background {
                    shape.fill(RoundtripPalette.control)
                        .opacity(enabled && (hovered || focused || pressed) ? 1 : 0)
                        .animation(reduced ? nil : RoundtripMotion.hover, value: hovered)
                }
                .overlay { if focused { shape.strokeBorder(Color.accentColor, lineWidth: 2) } }
                .opacity(pressed ? 0.75 : 1)
                .scaleEffect(pressed && !reduced ? 0.96 : 1)
                .animation(reduced ? nil : RoundtripMotion.press, value: pressed)
                .onHover { hovered = $0 }
        }
    }
}

extension View {
    func noticeTransition<Value: Equatable>(_ value: Value) -> some View {
        modifier(NoticeTransition(value: value))
    }
}

private struct NoticeTransition<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduced

    func body(content: Content) -> some View {
        content.animation(reduced ? nil : RoundtripMotion.notice, value: value)
    }
}
