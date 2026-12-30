import AppKit
import RoundtripCore
import SwiftUI
import UniformTypeIdentifiers

struct UsageExportSheet: View {
    let databaseURL: URL
    @Environment(\.dismiss) private var dismiss
    @State private var start = Calendar.current.date(byAdding: .day, value: -6, to: Date()) ?? Date()
    @State private var end = Date()
    @State private var exporting = false
    @State private var failed = false
    @AccessibilityFocusState private var errorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Export Usage").roundtripFont(.headline).accessibilityAddTraits(.isHeader)
            Text("The CSV includes saved network names and bytes downloaded and uploaded per minute. Both dates are included. Timestamps use UTC.")
                .fixedSize(horizontal: false, vertical: true)
            Form {
                DatePicker("From", selection: $start, in: ...Date(), displayedComponents: .date)
                DatePicker("Through", selection: $end, in: ...Date(), displayedComponents: .date)
            }
            .formStyle(.columns)
            if interval == nil {
                Text("Choose an end date on or after the start date.").foregroundStyle(.red)
            } else if failed {
                Text("Couldn’t export usage. Check storage or choose another location.")
                    .foregroundStyle(.red)
                    .accessibilityFocused($errorFocused)
                    .onAppear { errorFocused = true }
            }
            HStack {
                if exporting { ProgressView().controlSize(.small).accessibilityLabel("Exporting usage") }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save…") { Task { await save() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(interval == nil)
            }
        }
        .roundtripFont(.body)
        .padding(24)
        .frame(width: 400)
        .disabled(exporting)
        .interactiveDismissDisabled(exporting)
    }

    private var interval: DateInterval? {
        UsageExport.interval(from: start, through: end)
    }

    private func save() async {
        guard !exporting, let interval else { return }
        exporting = true
        defer { exporting = false }
        failed = false
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "Roundtrip.csv"
        guard await panel.begin() == .OK, let url = panel.url else { return }
        do {
            try await UsageExport.write(databaseURL: databaseURL, interval: interval, destination: url)
            dismiss()
        } catch {
            failed = true
        }
    }
}
