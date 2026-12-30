import Foundation
import RoundtripCore

enum UsageStorageStatus: Equatable {
    case saved(updatedAt: Date)
    case stale(lastUpdated: Date?)
    case liveOnly

    var needsAttention: Bool {
        if case .saved = self { return false }
        return true
    }

    var lastUpdated: Date? {
        switch self {
        case .saved(let date): date
        case .stale(let date): date
        case .liveOnly: nil
        }
    }
}

struct NetworkListRow: Identifiable, Equatable {
    let usage: NetworkUsage
    let sessionCount: Int
    let lastSeen: Date?

    var id: String {
        usage.id
    }
}

struct MenuBarUsage {
    let text: String
    let description: String
    let warning: Bool
}

struct NetworkStatus {
    var connection: NetworkConnection?
    var lastSampleDate: Date?
    var rate: TransferRate?
    var today = UsageSummary()
    var todayChartPoints: [UsageChartPoint] = []
    var selectedChartPoints: [UsageChartPoint] = []
    var periodReferenceDate = Date()
    var selectedPeriod: UsageSelection = .today
    var selectedInterval: DateInterval?
    var selectedSummary = UsageSummary()
    var networks: [NetworkUsage] = []
    var networkFilter: NetworkDateFilter = .today
    var networkInterval: DateInterval?
    var detailFilter: NetworkDateFilter = .today
    var detailAllTime: Bool { detailFilter == .allTime }
    var detailChartDay: Date?
    var detailGranularity: UsageChartGranularity = .hourly
    var networkList: [NetworkListRow] = []
    var selectedNetwork: NetworkConnection?
    var detailPeriod: UsageSelection { detailFilter.calendarPeriod ?? .today }
    var detailInterval: DateInterval?
    var detailSummary = UsageSummary()
    var detailChartPoints: [UsageChartPoint] = []
    var detailSessionCount = 0
    var detailLifetimeSessions = 0
    var detailFirstSeen: Date?
    var detailAverageSession: TimeInterval?
    var currentSession: UsageSession?
    var didResetBaseline = false
    var storage: UsageStorageStatus = .liveOnly
    var locationPermissionDenied = false
    var latestActivity: Date?
    var detailLatestActivity: Date?
    var selectedChange: Double?
    var detailChange: Double?
    var hasStoredUsage: Bool { latestActivity != nil }
    var todayUsageAvailable = false
    var overviewUsageAvailable = false
    var detailUsageAvailable = false

    var menuBarUsage: MenuBarUsage {
        guard todayUsageAvailable else {
            let loading = lastSampleDate == nil && storage == .liveOnly
            return MenuBarUsage(
                text: "—",
                description: loading ? "Checking usage…" : "Today’s usage unavailable",
                warning: !loading
            )
        }

        let value = today.totalBytes == 0 ? "0 B" : UsageByteFormatter.string(from: today.totalBytes)
        let total = "\(value) today across all networks"
        switch storage {
        case .saved:
            return MenuBarUsage(text: value, description: total, warning: false)
        case .stale:
            return MenuBarUsage(text: value, description: "\(total), may be out of date", warning: true)
        case .liveOnly:
            return MenuBarUsage(text: value, description: "\(total), live only since launch", warning: true)
        }
    }

    var selectedLiveWiFi: NetworkConnection? {
        guard let connection, connection.id == selectedNetwork?.id,
              connection.identifier.hasPrefix("wifi:ssid:") else { return nil }
        return connection
    }

    var networkNameWarning: String? {
        guard let connection, connection.identifier.hasPrefix("wifi:"), !connection.networkNameAvailable else { return nil }
        return "Wi-Fi name unavailable. Usage is still tracked."
    }

    var statusText: String {
        guard let connection else { return "Not connected" }
        return "Connected to \(connection.displayName)"
    }
}

extension NetworkConnection {
    var icon: (symbol: String, label: String) {
        if identifier.hasPrefix("wifi:") { return ("wifi", "Wi-Fi") }
        if identifier.hasPrefix("ethernet:") { return ("cable.connector", "Ethernet") }
        if identifier.hasPrefix("cellular:") { return ("antenna.radiowaves.left.and.right", "Cellular") }
        if identifier.hasPrefix("vpn:") || interfaceName.hasPrefix("utun") { return ("lock.shield", "VPN") }
        return ("network", "Network")
    }
}
