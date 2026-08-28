import Combine
import Foundation
import RoundtripCore
import UserNotifications

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var status = NetworkStatus()

    private var accountingEngine = UsageAccountingEngine()
    private let sampleProvider: NetworkSampleProviding
    private let store: UsageStore?
    private let calendar = Calendar.autoupdatingCurrent
    private var lastConnectionIdentifier: String?
    private var loggedNetworkNameWarning = false

    init(
        sampleProvider: NetworkSampleProviding = SystemNetworkSampleProvider(),
        store: UsageStore? = nil
    ) {
        self.sampleProvider = sampleProvider
        self.store = store ?? Self.makeDefaultStore()
        status.locationPermissionDenied = sampleProvider.locationPermissionDenied

        if let store = self.store {
            do {
                try store.closeOpenSessions(at: Date())
                refreshSummaries(at: Date())
                RoundtripDiagnostics.persistence.info("Local usage database opened")
            } catch {
                status.persistenceError = error.localizedDescription
                RoundtripDiagnostics.persistence.error("Could not recover local usage database: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            RoundtripDiagnostics.persistence.error("Local usage database unavailable; monitoring will remain in memory")
        }

        self.sampleProvider.onSample = { [weak self] sample in
            Task { @MainActor [weak self] in
                self?.consume(sample)
            }
        }
        self.sampleProvider.start()
    }

    func selectPeriod(_ period: UsagePeriod) {
        guard status.selectedPeriod != period else { return }
        RoundtripDiagnostics.ui.info("Selected overview period \(period.rawValue, privacy: .public)")
        status.selectedPeriod = period
        refreshSummaries(at: Date())
    }

    func refresh() {
        refreshSummaries(at: Date())
    }

    func resetToday() {
        let interval = UsageAggregator.range(for: .today, now: Date(), calendar: calendar)

        do {
            try store?.clearUsage(in: interval)
            status.didResetToday = true
            status.persistenceError = nil
            if store != nil {
                refreshSummaries(at: Date())
            } else {
                status.today = UsageSummary()
                status.todayChartPoints = []
                status.networks = []
                if status.selectedPeriod == .today {
                    status.selectedSummary = UsageSummary()
                }
                refreshNetworkDetail(at: Date())
            }
            RoundtripDiagnostics.persistence.info("Reset usage buckets for the current local calendar day")
        } catch {
            status.persistenceError = error.localizedDescription
            RoundtripDiagnostics.persistence.error("Could not reset today’s usage: \(error.localizedDescription, privacy: .public)")
        }
    }

    func clearHistory() {
        do {
            try store?.clearHistory()
            status.networkList = []
            UserDefaults.standard.removeObject(forKey: "dataLimitNotifiedNetworks")
            refreshSummaries(at: Date())
            RoundtripDiagnostics.persistence.info("Cleared all usage history")
        } catch {
            status.persistenceError = error.localizedDescription
            RoundtripDiagnostics.persistence.error("Could not clear usage history: \(error.localizedDescription, privacy: .public)")
        }
    }

    func selectNetwork(_ connection: NetworkConnection) {
        RoundtripDiagnostics.ui.info("Opened network detail for interface \(connection.interfaceName, privacy: .public)")
        status.selectedNetwork = connection
        status.detailPeriod = .today
        refreshNetworkDetail(at: Date())
    }

    func selectDetailPeriod(_ period: UsagePeriod) {
        guard status.detailPeriod != period else { return }
        RoundtripDiagnostics.ui.info("Selected network detail period \(period.rawValue, privacy: .public)")
        status.detailPeriod = period
        refreshNetworkDetail(at: Date())
    }

    private func consume(_ sample: NetworkSample) {
        let event = accountingEngine.process(sample)
        status.didResetToday = false
        let connectionIdentifier = sample.connection?.identifier
        if connectionIdentifier != lastConnectionIdentifier {
            if let connection = sample.connection {
                RoundtripDiagnostics.monitoring.info("Network session changed on interface \(connection.interfaceName, privacy: .public)")
            } else {
                RoundtripDiagnostics.monitoring.info("Network disconnected; active session closed")
            }
            lastConnectionIdentifier = connectionIdentifier
            loggedNetworkNameWarning = false
        }

        if sample.connection?.networkNameAvailable == false, !loggedNetworkNameWarning {
            RoundtripDiagnostics.monitoring.warning("Wi-Fi name unavailable; continuing with interface attribution")
            loggedNetworkNameWarning = true
        }
        if event.startedNewSession, let session = event.activeSession {
            RoundtripDiagnostics.monitoring.info("Started usage session on interface \(session.connection.interfaceName, privacy: .public)")
        }
        if let completedSession = event.completedSession {
            RoundtripDiagnostics.monitoring.info("Closed usage session on interface \(completedSession.connection.interfaceName, privacy: .public); bytes=\(completedSession.totalBytes, privacy: .public)")
        }
        if event.resetBaseline {
            RoundtripDiagnostics.monitoring.warning("Interface counters moved backwards; baseline reset")
        }
        status.connection = sample.connection
        status.currentSession = event.activeSession
        status.lastSampleDate = sample.date
        status.didResetBaseline = event.resetBaseline
        status.locationPermissionDenied = sampleProvider.locationPermissionDenied

        if let store {
            do {
                try store.record(
                    event: event,
                    observedAt: sample.date,
                    bucketStart: UsageAggregator.bucketStart(for: sample.date, calendar: calendar)
                )
                refreshSummaries(at: sample.date)
                status.persistenceError = nil
            } catch {
                status.persistenceError = error.localizedDescription
                RoundtripDiagnostics.persistence.error("Could not persist usage sample: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            status.today.add(event.delta)
            if event.delta != .zero {
                status.hasStoredUsage = true
            }
            if status.selectedPeriod == .today {
                status.selectedSummary = status.today
            }
        }
    }

    private func refreshSummaries(at date: Date) {
        guard let store else { return }
        let todayInterval = UsageAggregator.range(for: .today, now: date, calendar: calendar)
        let selectedInterval = UsageAggregator.range(
            for: status.selectedPeriod,
            now: date,
            calendar: calendar,
            statsRolloverDay: AppPreferences.statsRolloverDay
        )
        do {
            status.today = try store.summary(in: todayInterval)
            status.hasStoredUsage = try store.hasUsage()
            status.todayChartPoints = try store.hourlyChartPoints(
                in: todayInterval,
                calendar: calendar
            )
            status.selectedSummary = try store.summary(in: selectedInterval)
            status.selectedChartPoints = try store.chartPoints(
                in: selectedInterval,
                granularity: UsageAggregator.overviewChartGranularity(for: status.selectedPeriod),
                calendar: calendar
            )
            status.networks = try store.networkUsages(in: selectedInterval)
            refreshNetworkList(at: date)
            refreshNetworkDetail(at: date)
        } catch {
            status.persistenceError = error.localizedDescription
        }
    }

    private func refreshNetworkList(at date: Date) {
        guard let store else { return }
        let allTime = DateInterval(start: .distantPast, end: date)

        do {
            let usages = try store.networkUsages(in: allTime)
            let sessions = try store.sessions()
            var counts: [String: Int] = [:]
            var lastSeen: [String: Date] = [:]

            for session in sessions {
                counts[session.connection.identifier, default: 0] += 1
                let seenAt = session.endedAt ?? session.startedAt
                if seenAt > (lastSeen[session.connection.identifier] ?? .distantPast) {
                    lastSeen[session.connection.identifier] = seenAt
                }
            }

            status.networkList = usages.map { usage in
                NetworkListRow(
                    usage: usage,
                    sessionCount: counts[usage.connection.identifier] ?? 0,
                    lastSeen: lastSeen[usage.connection.identifier]
                )
            }
            checkDataLimits(usages)
        } catch {
            status.persistenceError = error.localizedDescription
        }
    }

    private func checkDataLimits(_ usages: [NetworkUsage]) {
        guard AppPreferences.dataLimitWarning else { return }
        let defaults = UserDefaults.standard
        let notifiedKey = "dataLimitNotifiedNetworks"
        var notified = Set(defaults.stringArray(forKey: notifiedKey) ?? [])
        let thresholdFraction = Double(AppPreferences.warnAtPercent) / 100

        for usage in usages where !notified.contains(usage.connection.identifier) {
            guard let limit = AppPreferences.limitBytes(for: usage.connection.identifier),
                  limit > 0,
                  Double(usage.summary.totalBytes) >= Double(limit) * thresholdFraction else {
                continue
            }
            notified.insert(usage.connection.identifier)
            notifyLimitReached(network: usage.connection.displayName)
            RoundtripDiagnostics.ui.info(
                "Data limit threshold reached for \(usage.connection.displayName, privacy: .public)"
            )
        }
        defaults.set(Array(notified), forKey: notifiedKey)
    }

    private func notifyLimitReached(network: String) {
        let content = UNMutableNotificationContent()
        content.title = "Data limit reached"
        content.body = "\(network) exceeded \(AppPreferences.warnAtPercent)% of its data limit."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "data-limit.\(network)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func refreshNetworkDetail(at date: Date) {
        guard let store, let connection = status.selectedNetwork else {
            status.detailSummary = UsageSummary()
            status.detailChartPoints = []
            return
        }

        let interval = UsageAggregator.range(
            for: status.detailPeriod,
            now: date,
            calendar: calendar,
            statsRolloverDay: AppPreferences.statsRolloverDay
        )
        do {
            status.detailSummary = try store.summary(
                in: interval,
                networkIdentifier: connection.identifier
            )
            status.detailChartPoints = try store.chartPoints(
                in: interval,
                networkIdentifier: connection.identifier,
                granularity: UsageAggregator.chartGranularity(for: status.detailPeriod),
                calendar: calendar
            )
            let sessions = try store.sessions().filter {
                $0.connection.identifier == connection.identifier
            }
            status.detailSessionCount = sessions.count
            status.detailFirstSeen = sessions.map(\.startedAt).min()
            let durations = sessions.map { session -> TimeInterval in
                let end = session.endedAt ?? date
                return end.timeIntervalSince(session.startedAt)
            }
            status.detailAverageSession = durations.isEmpty
                ? nil
                : durations.reduce(0, +) / Double(durations.count)
        } catch {
            status.persistenceError = error.localizedDescription
        }
    }

    private static func makeDefaultStore() -> UsageStore? {
        try? UsageStore(databaseURL: UsageStore.defaultDatabaseURL)
    }
}
