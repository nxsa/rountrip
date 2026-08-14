import Foundation
import RoundtripCore

struct NetworkStatus {
    var connection: NetworkConnection?
    var lastSampleDate: Date?
    var today = UsageSummary()
    var todayChartPoints: [UsageChartPoint] = []
    var selectedPeriod: UsagePeriod = .today
    var selectedSummary = UsageSummary()
    var networks: [NetworkUsage] = []
    var selectedNetwork: NetworkConnection?
    var detailPeriod: UsagePeriod = .today
    var detailSummary = UsageSummary()
    var detailChartPoints: [UsageChartPoint] = []
    var currentSession: UsageSession?
    var didResetBaseline = false
    var didResetToday = false
    var persistenceError: String?

    var networkNameWarning: String? {
        guard connection != nil, connection?.networkNameAvailable == false else { return nil }
        return "Wi-Fi name unavailable; usage is still tracked by interface."
    }

    var statusText: String {
        guard let connection else { return "Not connected" }
        return "Connected to \(connection.displayName)"
    }
}
