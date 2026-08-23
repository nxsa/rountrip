import AppKit
import SwiftUI

struct MenuBarPopoverStateView: View {
    enum Kind {
        case empty
        case disconnected
        case error
    }

    let kind: Kind
    let onAction: (() -> Void)?
    let messageOverride: String?
    let actionTitleOverride: String?

    init(
        kind: Kind,
        onAction: (() -> Void)?,
        messageOverride: String? = nil,
        actionTitleOverride: String? = nil
    ) {
        self.kind = kind
        self.onAction = onAction
        self.messageOverride = messageOverride
        self.actionTitleOverride = actionTitleOverride
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Roundtrip")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
            }
            .frame(height: 44)
            .padding(.horizontal, 12)

            Divider()

            VStack(spacing: 8) {
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(iconColor)
                    .frame(width: 36, height: 36)
                    .background(iconColor.opacity(0.1))
                    .clipShape(Circle())

                VStack(spacing: 4) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                    Text(messageOverride ?? message)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let onAction {
                    Button(actionTitleOverride ?? actionTitle, action: onAction)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .font(.system(size: 11))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .frame(width: 320, height: 242)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var iconName: String {
        switch kind {
        case .empty: "externaldrive"
        case .disconnected: "wifi.slash"
        case .error: "exclamationmark.triangle"
        }
    }

    private var iconColor: Color {
        switch kind {
        case .empty, .disconnected: .secondary
        case .error: .red
        }
    }

    private var title: String {
        switch kind {
        case .empty: "No data yet"
        case .disconnected: "Not connected"
        case .error: "Tracking paused"
        }
    }

    private var message: String {
        switch kind {
        case .empty:
            "Roundtrip starts tracking as soon as you connect to a Wi-Fi network."
        case .disconnected:
            "You’re not on a Wi-Fi network. Usage tracking will resume automatically."
        case .error:
            "Roundtrip needs Location Services permission to identify Wi-Fi networks."
        }
    }

    private var actionTitle: String {
        switch kind {
        case .empty: ""
        case .disconnected: "Open Wi-Fi Settings…"
        case .error: "Open Location Settings…"
        }
    }
}
