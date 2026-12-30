import AppKit
import SwiftUI

struct MenuBarModePicker: View {
    @AppStorage(MenuBarMode.preferenceKey) private var mode = MenuBarMode.dailyTotal

    var body: some View {
        Picker("Menu bar display", selection: $mode) {
            ForEach(MenuBarMode.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
    }
}

struct MenuBarExtraLabel: View {
    @ObservedObject var state: AppState
    let mode: MenuBarMode

    var body: some View {
        let usage = mode.display(for: state.status)
        HStack(spacing: 4) {
            if usage.warning {
                Image(systemName: "exclamationmark.triangle")
            }
            if let direction = mode.directionSymbol {
                Image(systemName: direction)
            } else if !usage.warning {
                Image(nsImage: RoundtripMark.menuBar)
                    .renderingMode(.template)
            }
            if mode != .iconOnly {
                Text(usage.text)
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Roundtrip")
        .accessibilityValue(usage.description)
        .help("Roundtrip · \(usage.description)")
    }
}
