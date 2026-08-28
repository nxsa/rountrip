import RoundtripCore
import SwiftUI

struct UsageBarChart: View {
    let points: [UsageChartPoint]
    let label: (Date) -> String
    @Binding var selectedPoint: UsageChartPoint?
    var highlightBusiest = false
    var topPadding: CGFloat = 8

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedPoint = nil
                }

            GeometryReader { geometry in
                let maximum = max(points.map(\.summary.totalBytes).max() ?? 0, 1)
                let busiestID = points.max { $0.summary.totalBytes < $1.summary.totalBytes }?.id
                let gap: CGFloat = points.count > 10 ? 3 : 8
                let columnWidth = max(
                    (geometry.size.width - gap * CGFloat(max(points.count - 1, 0))) / CGFloat(max(points.count, 1)),
                    1
                )
                let scale = max(geometry.size.height - topPadding, 1)

                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(points) { point in
                        column(
                            point,
                            maximum: maximum,
                            busiestID: busiestID,
                            scale: scale,
                            width: columnWidth
                        )
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                selectedPoint = nil
            }

            if let point = selectedPoint {
                selectionCapsule(point)
                    .zIndex(1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func column(
        _ point: UsageChartPoint,
        maximum: UInt64,
        busiestID: Date?,
        scale: CGFloat,
        width: CGFloat
    ) -> some View {
        let downloadHeight = CGFloat(point.summary.downloadedBytes) / CGFloat(maximum) * scale
        let uploadHeight = CGFloat(point.summary.uploadedBytes) / CGFloat(maximum) * scale
        let isSelected = selectedPoint?.id == point.id
        let useBusiestColor = highlightBusiest && point.id == busiestID

        return VStack(spacing: 1) {
            if downloadHeight > 0 {
                Rectangle()
                    .fill(useBusiestColor ? RoundtripPalette.chartBar : RoundtripPalette.chartBarDim)
                    .frame(height: max(downloadHeight, 2))
                    .clipShape(UnevenRoundedRectangle(
                        topLeadingRadius: 2,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 2
                    ))
            }
            if uploadHeight > 0 {
                Rectangle()
                    .fill(RoundtripPalette.green)
                    .frame(height: max(uploadHeight, 2))
                    .clipShape(UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: 2,
                        bottomTrailingRadius: 2,
                        topTrailingRadius: 0
                    ))
            }
        }
        .frame(width: width)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(RoundtripPalette.textPrimary.opacity(0.8), lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .highPriorityGesture(
            TapGesture().onEnded {
                guard point.summary.totalBytes > 0 else {
                    selectedPoint = nil
                    return
                }
                selectedPoint = point
            }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(point.date))
        .accessibilityValue(
            "Total \(UsageByteFormatter.string(from: point.summary.totalBytes)), "
                + "down \(UsageByteFormatter.string(from: point.summary.downloadedBytes)), "
                + "up \(UsageByteFormatter.string(from: point.summary.uploadedBytes))"
        )
        .accessibilityHint("Shows the total, download, and upload for this point")
    }

    private func selectionCapsule(_ point: UsageChartPoint) -> some View {
        HStack(spacing: 8) {
            Text(label(point.date))
                .fontWeight(.medium)
                .foregroundStyle(RoundtripPalette.textPrimary)
            Text("·")
                .foregroundStyle(RoundtripPalette.textSecondary)
            selectionValue("Total", value: point.summary.totalBytes, color: RoundtripPalette.textPrimary)
            selectionValue("Down", value: point.summary.downloadedBytes, color: RoundtripPalette.accent)
            selectionValue("Up", value: point.summary.uploadedBytes, color: RoundtripPalette.green)
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.regularMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(RoundtripPalette.textPrimary.opacity(0.12), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
    }

    private func selectionValue(_ title: String, value: UInt64, color: Color) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .foregroundStyle(RoundtripPalette.textSecondary)
            Text(UsageByteFormatter.string(from: value))
                .fontWeight(.semibold)
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }
}
