import AppKit
import RoundtripCore
import SwiftUI

struct MenuBarExtraLabel: View {
    @ObservedObject var state: AppState

    var body: some View {
        let uploadValue = UsageByteFormatter.string(from: state.status.today.uploadedBytes)

        HStack(spacing: 6) {
            Image(systemName: Self.statusIconName)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 14, height: 14)
            Text(uploadValue)
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Roundtrip, \(uploadValue) uploaded today")
    }

    private static let statusIconName: String = {
        let candidates = [
            "arrow.2.circlepath",
            "arrow.triangle.2.circlepath",
            "arrow.left.arrow.right",
        ]
        for name in candidates where NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil {
            return name
        }
        return "arrow.left.arrow.right"
    }()
}
