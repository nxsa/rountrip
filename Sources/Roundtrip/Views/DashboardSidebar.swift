import AppKit
import SwiftUI

enum DashboardSection: String, CaseIterable, Hashable {
    case overview
    case networks
    case detail
}

struct DashboardSidebar: View {
    let selected: DashboardSection
    let onSelect: (DashboardSection) -> Void
    var onSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            sidebarItem(.overview, icon: "gauge", title: "Overview")
            sidebarItem(.networks, icon: "wifi", title: "Networks")
            settingsItem
            Spacer(minLength: 0)
            appBadge
        }
        .padding(.horizontal, 10)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .frame(width: 190)
        .frame(maxHeight: .infinity)
        .background(RoundtripPalette.sidebar)
    }

    private func sidebarItem(_ target: DashboardSection, icon: String, title: String) -> some View {
        let isSelected = selected == target
        return Button {
            onSelect(target)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 15)
                    .foregroundStyle(isSelected ? RoundtripPalette.accent : RoundtripPalette.textSecondary)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? RoundtripPalette.textPrimary : RoundtripPalette.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(isSelected ? RoundtripPalette.control : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var settingsItem: some View {
        Button(action: onSettings) {
            HStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 15)
                    .foregroundStyle(RoundtripPalette.textSecondary)
                Text("Settings")
                    .font(.system(size: 13))
                    .foregroundStyle(RoundtripPalette.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var appBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: Self.logoIcon)
                .font(.system(size: 11, weight: .medium))
                .frame(width: 13)
            Text(Self.appName)
                .font(.system(size: 11))
                .lineLimit(1)
        }
        .foregroundStyle(RoundtripPalette.textTertiary)
        .padding(.leading, 10)
    }

    private static var appName: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return version.map { "Roundtrip \($0)" } ?? "Roundtrip"
    }

    private static let logoIcon: String = {
        let candidates = ["arrow.2.circlepath", "arrow.triangle.2.circlepath", "arrow.left.arrow.right"]
        for name in candidates where NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil {
            return name
        }
        return "arrow.left.arrow.right"
    }()
}
