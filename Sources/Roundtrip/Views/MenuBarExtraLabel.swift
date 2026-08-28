import AppKit
import RoundtripCore
import SwiftUI

struct MenuBarExtraLabel: View {
    @AppStorage("showMenuBarUsage") private var showMenuBarUsage = true
    @AppStorage("menuBarMetric") private var menuBarMetric = "total"
    @ObservedObject var state: AppState

    var body: some View {
        let value = UsageByteFormatter.string(from: metricBytes)

        HStack(spacing: 6) {
            Image(systemName: Self.statusIconName)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 14, height: 14)
            if showMenuBarUsage {
                Text(value)
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Roundtrip, \(value) \(menuBarMetric) today")
    }

    private var metricBytes: UInt64 {
        switch menuBarMetric {
        case "down":
            return state.status.today.downloadedBytes
        case "up":
            return state.status.today.uploadedBytes
        default:
            return state.status.today.totalBytes
        }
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
