import Foundation
import RoundtripCore

enum MenuBarPopoverState {
    case normal
    case empty
    case disconnected
    case error
}

struct NetworkListRow: Identifiable {
    let usage: NetworkUsage
    let sessionCount: Int
    let lastSeen: Date?

    var id: String {
        usage.id
    }
}

struct NetworkStatus {
    var connection: NetworkConnection?
    var lastSampleDate: Date?
    var today = UsageSummary()
    var todayChartPoints: [UsageChartPoint] = []
    var selectedChartPoints: [UsageChartPoint] = []
    var selectedPeriod: UsagePeriod = .today
    var selectedSummary = UsageSummary()
    var networks: [NetworkUsage] = []
    var networkList: [NetworkListRow] = []
    var selectedNetwork: NetworkConnection?
    var detailPeriod: UsagePeriod = .today
    var detailSummary = UsageSummary()
    var detailChartPoints: [UsageChartPoint] = []
    var detailSessionCount = 0
    var detailFirstSeen: Date?
    var detailAverageSession: TimeInterval?
    var currentSession: UsageSession?
    var didResetBaseline = false
    var didResetToday = false
    var persistenceError: String?
    var locationPermissionDenied = false
    var hasStoredUsage = false

    var popoverState: MenuBarPopoverState {
        if locationPermissionDenied || persistenceError != nil {
            return .error
        }
        if !hasStoredUsage {
            return .empty
        }
        if connection == nil {
            return .disconnected
        }
        return .normal
    }

    var networkNameWarning: String? {
        guard connection != nil, connection?.networkNameAvailable == false else { return nil }
        return "Wi-Fi name unavailable; usage is still tracked by interface."
    }

    var statusText: String {
        guard let connection else { return "Not connected" }
        return "Connected to \(connection.displayName)"
    }
}
