import AppKit
import RoundtripCore
import SwiftUI

struct NetworksListView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Rectangle()
                .fill(RoundtripPalette.separator)
                .frame(height: 1)
            bodyContent
        }
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            Text("Networks")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(RoundtripPalette.textPrimary)
            Spacer(minLength: 0)
            searchField
        }
        .padding(.horizontal, 20)
        .frame(height: 53)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(RoundtripPalette.textTertiary)
            TextField("Search", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(RoundtripPalette.textPrimary)
        }
        .padding(.horizontal, 10)
        .frame(width: 200, height: 25)
        .background(RoundtripPalette.control)
        .clipShape(Capsule())
        .accessibilityLabel("Search networks")
    }

    private var bodyContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if filteredRows.isEmpty {
                    emptyState
                } else {
                    headerRow
                    Rectangle()
                        .fill(RoundtripPalette.separator)
                        .frame(height: 1)
                    ForEach(Array(filteredRows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 {
                            Rectangle()
                                .fill(RoundtripPalette.separator)
                                .frame(height: 1)
                        }
                        networkRow(row)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var filteredRows: [NetworkListRow] {
        guard !searchText.isEmpty else { return state.status.networkList }
        return state.status.networkList.filter { row in
            row.usage.connection.displayName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var emptyState: some View {
        Text(
            state.status.networkList.isEmpty
                ? "No networks tracked yet"
                : "No networks match \"\(searchText)\""
        )
        .font(.system(size: 13))
        .foregroundStyle(RoundtripPalette.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 16)
    }

    private var headerRow: some View {
        HStack(spacing: 0) {
            header("Network", width: 170, alignment: .leading)
            header("Last seen", width: 95, alignment: .leading)
            header("Sessions", width: 62, alignment: .trailing)
            header("Down", width: 70, alignment: .trailing)
            header("Up", width: 70, alignment: .trailing)
            header("Total", width: 54, alignment: .trailing)
            Spacer(minLength: 0)
        }
        .frame(height: 21)
    }

    private func header(_ title: String, width: CGFloat, alignment: Alignment) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(RoundtripPalette.textSecondary)
            .frame(width: width, alignment: alignment)
    }

    private func networkRow(_ row: NetworkListRow) -> some View {
        let connection = row.usage.connection
        let isCurrent = connection.identifier == state.status.connection?.identifier

        return Button {
            state.selectNetwork(connection)
            openWindow(id: "network-detail")
            NSApp.activate(ignoringOtherApps: true)
        } label: {
            HStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "wifi")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(
                            isCurrent
                                ? RoundtripPalette.green
                                : RoundtripPalette.textTertiary.opacity(0.7)
                        )
                    Text(connection.displayName)
                        .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                        .foregroundStyle(RoundtripPalette.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if isCurrent {
                        currentBadge
                    }
                }
                .frame(width: 170, alignment: .leading)

                cell(lastSeenLabel(row.lastSeen), width: 95, alignment: .leading)
                cell("\(row.sessionCount)", width: 62, alignment: .trailing)
                cell(
                    UsageByteFormatter.string(from: row.usage.summary.downloadedBytes),
                    width: 70,
                    alignment: .trailing
                )
                cell(
                    UsageByteFormatter.string(from: row.usage.summary.uploadedBytes),
                    width: 70,
                    alignment: .trailing
                )
                cell(
                    UsageByteFormatter.string(from: row.usage.summary.totalBytes),
                    width: 54,
                    alignment: .trailing,
                    emphasized: true
                )
                Spacer(minLength: 0)
            }
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var currentBadge: some View {
        Text("CURRENT")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(RoundtripPalette.accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundtripPalette.chartBarDim)
            .clipShape(Capsule())
    }

    private func cell(
        _ text: String,
        width: CGFloat,
        alignment: Alignment,
        emphasized: Bool = false
    ) -> some View {
        Text(text)
            .font(.system(size: 12, weight: emphasized ? .semibold : .regular))
            .foregroundStyle(
                emphasized
                    ? RoundtripPalette.textPrimary
                    : RoundtripPalette.textSecondary
            )
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: width, alignment: alignment)
    }

    private func lastSeenLabel(_ date: Date?) -> String {
        guard let date else { return "—" }
        let elapsed = Date().timeIntervalSince(date)
        if elapsed < 60 {
            return "Now"
        }
        let minutes = Int(elapsed / 60)
        if minutes < 60 {
            return "\(minutes)m ago"
        }
        let hours = minutes / 60
        if hours < 24 {
            return "\(hours)h ago"
        }
        let days = hours / 24
        if days < 7 {
            return "\(days)d ago"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = calendar.isDate(date, equalTo: Date(), toGranularity: .year)
            ? "MMM d"
            : "MMM d, yyyy"
        return formatter.string(from: date)
    }

    private var calendar: Calendar {
        .autoupdatingCurrent
    }
}
