import Charts
import RoundtripCore
import SwiftUI

struct NetworkDetailView: View {
    @ObservedObject var state: AppState

    var body: some View {
        Group {
            if let connection = state.status.selectedNetwork {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header(connection)
                        summary
                        usageChart
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(32)
                }
            } else {
                VStack(spacing: 8) {
                    Text("No network selected")
                        .font(.headline)
                    Text("Choose a network from the overview to see its history.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            }
        }
        .frame(minWidth: 620, minHeight: 440)
    }

    private func header(_ connection: NetworkConnection) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(connection.displayName)
                .font(.largeTitle.weight(.semibold))
            Text("Interface \(connection.interfaceName)")
                .foregroundStyle(.secondary)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text(state.status.detailPeriod.title)
                    .font(.headline)
                Spacer()
                Picker("Period", selection: Binding(
                    get: { state.status.detailPeriod },
                    set: { state.selectDetailPeriod($0) }
                )) {
                    ForEach([UsagePeriod.today, .thisWeek, .thisMonth], id: \.self) { period in
                        Text(period.shortTitle)
                            .tag(period)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)
            }

            Text(UsageByteFormatter.string(from: state.status.detailSummary.totalBytes))
                .font(.system(size: 36, weight: .semibold, design: .rounded))

            HStack(spacing: 24) {
                metric("Download", value: state.status.detailSummary.downloadedBytes, color: .blue)
                metric("Upload", value: state.status.detailSummary.uploadedBytes, color: .orange)
            }
            .foregroundStyle(.secondary)
        }
    }

    private var usageChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Usage over time")
                    .font(.headline)
                Spacer()
                HStack(spacing: 12) {
                    legend("Download", color: .blue)
                    legend("Upload", color: .orange)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if state.status.detailChartPoints.isEmpty {
                Text("No usage recorded for this period.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 220)
            } else {
                Chart(state.status.detailChartPoints) { point in
                    LineMark(
                        x: .value("Time", point.date),
                        y: .value("Download", Double(point.summary.downloadedBytes))
                    )
                    .foregroundStyle(.blue)
                    .interpolationMethod(.linear)

                    LineMark(
                        x: .value("Time", point.date),
                        y: .value("Upload", Double(point.summary.uploadedBytes))
                    )
                    .foregroundStyle(.orange)
                    .interpolationMethod(.linear)
                }
                .chartYAxis {
                    AxisMarks {
                        AxisGridLine()
                        AxisValueLabel()
                    }
                }
                .frame(height: 240)
            }
        }
    }

    private func metric(_ title: String, value: UInt64, color: Color) -> some View {
        Label {
            Text("\(title)  \(UsageByteFormatter.string(from: value))")
        } icon: {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
        }
    }

    private func legend(_ title: String, color: Color) -> some View {
        Label(title, systemImage: "circle.fill")
            .symbolRenderingMode(.palette)
            .foregroundStyle(color)
    }
}
