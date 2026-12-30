import AppKit
import RoundtripCore
import SwiftUI

struct NetworksListView: View {
    @ObservedObject var state: AppState
    @Binding var searchText: String
    @Binding var selection: String?
    let isActive: Bool
    let onOpenDetail: (NetworkConnection) -> Void

    @AppStorage("networks.sort") private var preference = "total.desc"
    @FocusState private var searching: Bool
    @FocusState private var tableFocused: Bool
    @State private var locateRequest = 0

    private var sortOrder: Binding<[KeyPathComparator<NetworkListRow>]> {
        Binding(get: { NetworkSort.restore(preference) }, set: { order in
            if let first = order.first { preference = NetworkSort.preference(first) }
        })
    }

    var body: some View {
        let rows = NetworkListRow.displayed(state.status.networkList, search: searchText, sort: sortOrder.wrappedValue)
        VStack(spacing: 0) {
            if state.status.storage.needsAttention {
                UsageStorageNotice(storage: state.status.storage, onRetry: state.refresh)
                    .padding([.horizontal, .top])
            }
            controls(count: rows.count)
            Divider()
            ScrollViewReader { proxy in
                GeometryReader { geometry in
                    table(rows, width: geometry.size.width)
                        .tableStyle(.inset(alternatesRowBackgrounds: false))
                        .focused($tableFocused)
                        .contextMenu(forSelectionType: String.self) { ids in
                            if let row = rows.first(where: { ids.contains($0.id) }) {
                                Button("Open Details") { open(row) }
                                Divider()
                                Button("Copy Name") { copy(row.name) }
                                Button("Copy Summary") { copy(summary(for: row)) }
                                Divider()
                            }
                            Button("Locate Current Network") { locateCurrent() }
                                .disabled(state.status.connection == nil || state.status.storage == .liveOnly)
                        } primaryAction: { ids in
                            if let row = rows.first(where: { ids.contains($0.id) }) { open(row) }
                        }
                        .overlay { if rows.isEmpty { emptyState } }
                }
                .task(id: isActive ? locateRequest : nil) {
                    guard isActive, let selection, rows.contains(where: { $0.id == selection }) else { return }
                    let query = searchText
                    await Task.yield()
                    guard !Task.isCancelled, !searching, searchText == query, self.selection == selection,
                          state.status.networkList.contains(where: { $0.id == selection }) else { return }
                    tableFocused = true
                    proxy.scrollTo(selection)
                }
            }
        }
        .noticeTransition(state.status.storage.needsAttention)
        .onSubmit(of: .search) {
            guard let first = rows.first else { return }
            selection = first.id
            searching = false
            tableFocused = true
        }
        .modifier(NetworkSearch(text: $searchText, focus: $searching))
        .background {
            if isActive {
                if #available(macOS 15, *) {
                    Button("Find Network") { searching = true }
                        .keyboardShortcut("f")
                        .focusable(false).opacity(0).accessibilityHidden(true)
                }
                if tableFocused, let row = rows.first(where: { $0.id == selection }) {
                    Button("Open Details") { open(row) }
                        .keyboardShortcut(.return, modifiers: [])
                        .focusable(false).opacity(0).accessibilityHidden(true)
                }
            }
        }
    }

    private func controls(count: Int) -> some View {
        HStack(spacing: 10) {
            RangeSelector(
                selected: state.status.networkFilter.calendarPeriod ?? .today,
                now: state.status.periodReferenceDate,
                onSelect: state.selectNetworkRange,
                networkFilter: state.status.networkFilter,
                applyFilter: state.applyNetworkFilter
            )
            Spacer(minLength: 0)
            Text(count == 1 ? "1 network" : "\(count) networks")
                .roundtripFont(.caption)
                .monospacedDigit().foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .disabled(state.status.storage == .liveOnly)
        .frame(minHeight: 32)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func table(_ rows: [NetworkListRow], width: CGFloat) -> some View {
        if #available(macOS 14, *) {
            CustomizableNetworks(rows: rows, selection: $selection, order: sortOrder) {
                nameColumn.customizationID("name").disabledCustomizationBehavior(.visibility)
                totalColumn.customizationID("total")
                downloadColumn.customizationID("download")
                uploadColumn.customizationID("upload")
                sessionsColumn.customizationID("sessions").defaultVisibility(width >= 710 ? .visible : .hidden)
                seenColumn.customizationID("seen").defaultVisibility(width >= 870 ? .visible : .hidden)
            }
        } else {
            Table(rows, selection: $selection, sortOrder: sortOrder) {
                nameColumn
                totalColumn
                downloadColumn
                uploadColumn
                sessionsColumn
                seenColumn
            }
        }
    }

    private var nameColumn: some TableColumnContent<NetworkListRow, KeyPathComparator<NetworkListRow>> {
        TableColumn("Network", value: \NetworkListRow.name) { row in
            let connection = row.usage.connection
            let current = row.id == state.status.connection?.id
            HStack(spacing: 6) {
                Image(systemName: connection.icon.symbol)
                    .frame(width: 16)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.name).roundtripFont(.subheadline, weight: .medium).lineLimit(1)
                    Text("\(connection.icon.label) · \(connection.interfaceName)")
                        .roundtripFont(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .help("\(row.name) · \(connection.icon.label) · \(connection.interfaceName)")
                if current {
                    Text("Current").roundtripFont(.caption, weight: .medium)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(.quaternary, in: Capsule()).fixedSize()
                }
                Spacer(minLength: 0)
                Button { open(row) } label: {
                    Label("Open Details", systemImage: "chevron.right")
                        .labelStyle(.iconOnly).frame(width: 22, height: 26).contentShape(Rectangle())
                }
                .buttonStyle(.borderless).help("Open Details")
            }.padding(.vertical, 4)
        }.width(min: 175, ideal: 235)
    }

    private var totalColumn: some TableColumnContent<NetworkListRow, KeyPathComparator<NetworkListRow>> {
        TableColumn("Total", value: \NetworkListRow.total) { row in
            number(UsagePlot.bytes(row.total), bold: true)
        }.width(min: 76, ideal: 90)
    }

    private var downloadColumn: some TableColumnContent<NetworkListRow, KeyPathComparator<NetworkListRow>> {
        TableColumn("Download", value: \NetworkListRow.download) { row in
            number(UsagePlot.bytes(row.download))
        }.width(min: 86, ideal: 96)
    }

    private var uploadColumn: some TableColumnContent<NetworkListRow, KeyPathComparator<NetworkListRow>> {
        TableColumn("Upload", value: \NetworkListRow.upload) { row in
            number(UsagePlot.bytes(row.upload))
        }.width(min: 76, ideal: 90)
    }

    private var sessionsColumn: some TableColumnContent<NetworkListRow, KeyPathComparator<NetworkListRow>> {
        TableColumn("Sessions", value: \NetworkListRow.sessionCount) { row in
            number(row.sessionCount.formatted())
        }.width(min: 72, ideal: 80)
    }

    private var seenColumn: some TableColumnContent<NetworkListRow, KeyPathComparator<NetworkListRow>> {
        TableColumn("Last seen (all time)", value: \NetworkListRow.seen) { row in
            Text(row.lastSeen?.formatted(date: .abbreviated, time: .shortened) ?? "—")
                .roundtripFont(.callout).lineLimit(1)
                .help("Last seen across all time")
        }.width(min: 115, ideal: 165)
    }

    private func number(_ value: String, bold: Bool = false) -> some View {
        Text(value).roundtripFont(.callout, weight: bold ? .semibold : .regular)
            .monospacedDigit().lineLimit(1).help(value)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            if !searchText.isEmpty {
                Text("No matching networks")
                Button("Clear Search") { clearSearch() }
            } else if state.status.storage.needsAttention {
                Text("Network history unavailable")
            } else {
                Text("No networks in this period")
                if state.status.networkFilter != .today {
                    Button("Show Today") { state.selectNetworkRange(.today) }
                }
            }
        }
        .foregroundStyle(.secondary)
    }

    private func clearSearch() {
        searchText = ""
        searching = false
    }

    private func open(_ row: NetworkListRow) {
        selection = row.id
        onOpenDetail(row.usage.connection)
    }

    private func locateCurrent() {
        guard let id = state.status.connection?.id else { return }
        clearSearch()
        if !state.status.networkList.contains(where: { $0.id == id }) {
            state.selectNetworkRange(.today)
        }
        selection = id
        locateRequest &+= 1
    }

    private func summary(for row: NetworkListRow) -> String {
        guard state.status.networkFilter != .allTime, let range = state.status.networkInterval else { return row.copySummary }
        let dates = range.start..<range.end.addingTimeInterval(-1)
        return dates.formatted(.interval.day().month(.abbreviated).year()) + " · " + row.copySummary
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

private struct NetworkSearch: ViewModifier {
    @Binding var text: String
    let focus: FocusState<Bool>.Binding

    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content.searchable(text: $text, placement: .toolbar, prompt: "Search networks")
                .searchFocused(focus)
        } else {
            content.searchable(text: $text, placement: .toolbar, prompt: "Search networks")
        }
    }
}

@available(macOS 14, *)
private struct CustomizableNetworks<Columns: TableColumnContent>: View
where Columns.TableRowValue == NetworkListRow, Columns.TableColumnSortComparator == KeyPathComparator<NetworkListRow> {
    let rows: [NetworkListRow]
    @Binding var selection: String?
    @Binding var order: [KeyPathComparator<NetworkListRow>]
    @SceneStorage("networks.columns") private var columns = TableColumnCustomization<NetworkListRow>()
    @TableColumnBuilder<NetworkListRow, KeyPathComparator<NetworkListRow>> var content: () -> Columns

    var body: some View {
        Table(rows, selection: $selection, sortOrder: $order, columnCustomization: $columns, columns: content)
    }
}
