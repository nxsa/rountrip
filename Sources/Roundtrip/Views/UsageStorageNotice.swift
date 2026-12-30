import SwiftUI

struct UsageStorageNotice: View {
    let storage: UsageStorageStatus
    let onRetry: () -> Void

    var body: some View {
        switch storage {
        case .saved:
            EmptyView()
        case .liveOnly:
            notice("Live only", detail: "Roundtrip is tracking today’s usage in memory.", symbol: "externaldrive.badge.exclamationmark")
        case .stale(let date):
            notice(
                date == nil ? "Usage history unavailable" : "Usage may be out of date",
                detail: date.map { "Last updated \($0.formatted(date: .abbreviated, time: .shortened))." }
                    ?? "Saved usage couldn’t be loaded.",
                symbol: "exclamationmark.triangle",
                canRetry: true
            )
        }
    }

    private func notice(_ title: String, detail: String, symbol: String, canRetry: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(RoundtripPalette.textSecondary)
                .help(title)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.semibold)
                    .foregroundStyle(RoundtripPalette.textPrimary)
                Text(detail)
                    .foregroundStyle(RoundtripPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            if canRetry {
                Button("Retry", action: onRetry)
                    .controlSize(.small)
            }
        }
        .roundtripFont(.caption)
        .padding(8)
        .background(RoundtripPalette.control, in: RoundedRectangle(cornerRadius: 6))
        .transition(.opacity)
    }
}

extension View {
    func dismissUsageSuccess(_ visible: Binding<Bool>, total: UInt64) -> some View {
        self.task(id: visible.wrappedValue) {
            guard visible.wrappedValue else { return }
            do {
                try await Task.sleep(for: .seconds(3))
                try Task.checkCancellation()
                visible.wrappedValue = false
            } catch {
                // SwiftUI cancels this timer when the message disappears.
            }
        }
        .onChange(of: total) { bytes in
            if bytes > 0 { visible.wrappedValue = false }
        }
        .onDisappear { visible.wrappedValue = false }
    }
}
