import SwiftUI
import UserNotifications

struct SettingsView: View {
    @ObservedObject var state: AppState

    @AppStorage("showMenuBarUsage") private var showMenuBarUsage = true
    @AppStorage("menuBarMetric") private var menuBarMetric = "total"
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("resetCycle") private var resetCycle = "1st of month"
    @AppStorage("ignoreLocalTraffic") private var ignoreLocalTraffic = false
    @AppStorage("pauseOnHotspot") private var pauseOnHotspot = false
    @AppStorage("dataLimitWarning") private var dataLimitWarning = false
    @AppStorage("warnAt") private var warnAt = "80% of limit"
    @AppStorage("defaultDataLimit") private var defaultDataLimit = "10"
    @AppStorage("defaultDataLimitUnit") private var defaultDataLimitUnit = "GB"

    @State private var launchAtLogin = LaunchAtLoginManager.isEnabled
    @State private var launchAtLoginError: String?
    @State private var showingClearConfirmation = false
    @State private var isDirty = false

    private let menuBarMetricOptions: [(key: String, label: String)] = [
        ("total", "Total usage"),
        ("down", "Download"),
        ("up", "Upload"),
    ]

    private let appearanceOptions: [(key: String, label: String)] = [
        ("system", "System"),
        ("light", "Light"),
        ("dark", "Dark"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Rectangle()
                .fill(RoundtripPalette.separator)
                .frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    generalSection
                    trackingSection
                    alertsSection
                    dataSection
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: showMenuBarUsage) { _ in markDirty() }
        .onChange(of: menuBarMetric) { _ in markDirty() }
        .onChange(of: appearance) { _ in markDirty() }
        .onChange(of: resetCycle) { _ in markDirty() }
        .onChange(of: ignoreLocalTraffic) { _ in markDirty() }
        .onChange(of: pauseOnHotspot) { _ in markDirty() }
        .onChange(of: dataLimitWarning) { newValue in
            markDirty()
            if newValue {
                requestNotificationPermission()
            }
        }
        .onChange(of: warnAt) { _ in markDirty() }
        .onChange(of: defaultDataLimit) { _ in markDirty() }
        .onChange(of: defaultDataLimitUnit) { _ in markDirty() }
        .confirmationDialog(
            "Clear all history?",
            isPresented: $showingClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear History", role: .destructive) {
                state.clearHistory()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Permanently deletes usage data for all networks.")
        }
    }

    private var toolbar: some View {
        HStack {
            Text("Settings")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(RoundtripPalette.textPrimary)
            Spacer(minLength: 0)
            if isDirty {
                Button(action: saveSettings) {
                    Text("Save")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 24)
                        .background(RoundtripPalette.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .animation(.easeOut(duration: 0.15), value: isDirty)
        .padding(.horizontal, 20)
        .frame(height: 47)
    }

    private func markDirty() {
        withAnimation(.easeOut(duration: 0.15)) {
            isDirty = true
        }
    }

    private func saveSettings() {
        UserDefaults.standard.synchronize()
        withAnimation(.easeOut(duration: 0.15)) {
            isDirty = false
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private var generalSection: some View {
        section("General") {
            toggleRow(
                title: "Launch at login",
                sub: launchAtLoginError,
                isOn: launchAtLoginBinding
            )
            rowSeparator
            toggleRow(
                title: "Show usage in menu bar",
                sub: "Displays live totals next to the icon",
                isOn: $showMenuBarUsage
            )
            rowSeparator
            popupRow(
                title: "Menu bar display",
                selection: $menuBarMetric,
                options: menuBarMetricOptions
            )
            rowSeparator
            popupRow(
                title: "Appearance",
                selection: $appearance,
                options: appearanceOptions
            )
        }
    }

    private var trackingSection: some View {
        section("Tracking") {
            popupRow(
                title: "Reset statistics",
                sub: "Usage counters roll over on this day",
                selection: $resetCycle,
                options: [
                    ("1st of month", "1st of month"),
                    ("15th of month", "15th of month"),
                    ("1st of week", "1st of week"),
                ]
            )
            rowSeparator
            toggleRow(
                title: "Ignore local traffic",
                sub: "Exclude LAN transfers from totals",
                isOn: $ignoreLocalTraffic
            )
            rowSeparator
            toggleRow(
                title: "Pause tracking on personal hotspot",
                isOn: $pauseOnHotspot
            )
        }
    }

    private var alertsSection: some View {
        section("Alerts") {
            toggleRow(
                title: "Data limit warning",
                sub: "Notify when a network exceeds its limit",
                isOn: $dataLimitWarning
            )
            rowSeparator
            popupRow(
                title: "Warn at",
                selection: $warnAt,
                options: [
                    ("50% of limit", "50% of limit"),
                    ("75% of limit", "75% of limit"),
                    ("80% of limit", "80% of limit"),
                    ("90% of limit", "90% of limit"),
                    ("95% of limit", "95% of limit"),
                ]
            )
            rowSeparator
            defaultDataLimitRow
        }
    }

    private var dataSection: some View {
        section("Data") {
            Button {
                showingClearConfirmation = true
            } label: {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Clear all history")
                            .font(.system(size: 13))
                            .foregroundStyle(RoundtripPalette.textPrimary)
                        Text("Permanently deletes usage data for all networks")
                            .font(.system(size: 11))
                            .foregroundStyle(RoundtripPalette.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Text("Clear History…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RoundtripPalette.red)
                        .padding(.horizontal, 12)
                        .frame(height: 23)
                        .background(RoundtripPalette.selected)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .padding(.horizontal, 12)
                .frame(height: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func section(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(RoundtripPalette.textTertiary)
            VStack(spacing: 0) {
                rows()
            }
            .background(RoundtripPalette.control)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private var rowSeparator: some View {
        Rectangle()
            .fill(RoundtripPalette.separator)
            .frame(height: 1)
    }

    private func toggleRow(
        title: String,
        sub: String? = nil,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(RoundtripPalette.textPrimary)
                if let sub {
                    Text(sub)
                        .font(.system(size: 11))
                        .foregroundStyle(
                            sub.contains("failed") || sub.contains("denied")
                                ? RoundtripPalette.red
                                : RoundtripPalette.textSecondary
                        )
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 12)
        .frame(height: sub == nil ? 40 : 48)
    }

    private func popupRow(
        title: String,
        sub: String? = nil,
        selection: Binding<String>,
        options: [(key: String, label: String)]
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(RoundtripPalette.textPrimary)
                if let sub {
                    Text(sub)
                        .font(.system(size: 11))
                        .foregroundStyle(RoundtripPalette.textSecondary)
                }
            }
            Spacer(minLength: 0)
            popupMenu(selection: selection, options: options)
        }
        .padding(.horizontal, 12)
        .frame(height: sub == nil ? 41 : 48)
    }

    private func popupMenu(
        selection: Binding<String>,
        options: [(key: String, label: String)]
    ) -> some View {
        Menu {
            ForEach(options, id: \.key) { option in
                Button(option.label) {
                    selection.wrappedValue = option.key
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(selectedLabel(selection.wrappedValue, options: options))
                    .font(.system(size: 12))
                    .foregroundStyle(RoundtripPalette.textPrimary)
                    .lineLimit(1)
                Image(systemName: "chevron.up.and.down")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(RoundtripPalette.textSecondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 23)
            .background(RoundtripPalette.selected)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private func selectedLabel(
        _ key: String,
        options: [(key: String, label: String)]
    ) -> String {
        options.first { $0.key == key }?.label ?? key
    }

    private var defaultDataLimitRow: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Default data limit")
                    .font(.system(size: 13))
                    .foregroundStyle(RoundtripPalette.textPrimary)
                Text("Applied to networks without their own limit")
                    .font(.system(size: 11))
                    .foregroundStyle(RoundtripPalette.textSecondary)
            }
            Spacer(minLength: 0)
            TextField("10", text: $defaultDataLimit)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 12))
                .frame(width: 64, height: 23)
                .padding(.horizontal, 6)
                .background(RoundtripPalette.selected)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            Menu {
                ForEach(["MB", "GB", "TB"], id: \.self) { unit in
                    Button("\(unit) / month") {
                        defaultDataLimitUnit = unit
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text("\(defaultDataLimitUnit) / month")
                        .font(.system(size: 12))
                        .foregroundStyle(RoundtripPalette.textPrimary)
                    Image(systemName: "chevron.up.and.down")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(RoundtripPalette.textSecondary)
                }
                .padding(.horizontal, 10)
                .frame(height: 23)
                .background(RoundtripPalette.selected)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { newValue in
                do {
                    try LaunchAtLoginManager.setEnabled(newValue)
                    launchAtLogin = newValue
                    launchAtLoginError = nil
                    markDirty()
                } catch {
                    launchAtLoginError = error.localizedDescription
                    markDirty()
                }
            }
        )
    }
}
