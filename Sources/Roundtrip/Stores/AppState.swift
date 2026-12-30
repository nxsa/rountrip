import Combine
import Foundation
import RoundtripCore

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var status = NetworkStatus()

    private struct PendingSample {
        let event: AccountingEvent
        let observedAt: Date
        let bucketStart: Date
    }

    private var accountingEngine = UsageAccountingEngine()
    private let sampleProvider: NetworkSampleProviding
    private let store: UsageStore?
    private let calendar = Calendar.autoupdatingCurrent
    private var pendingSamples: [PendingSample] = []
    private var liveDayStart: Date?
    private var lastConnectionIdentifier: String?
    private var loggedNetworkNameWarning = false

    init(
        sampleProvider: NetworkSampleProviding = SystemNetworkSampleProvider(),
        store: UsageStore? = nil,
        databaseURL: URL = UsageStore.defaultDatabaseURL
    ) {
        self.sampleProvider = sampleProvider
        self.store = store ?? (try? UsageStore(databaseURL: databaseURL))
        status.locationPermissionDenied = sampleProvider.locationPermissionDenied

        if let store = self.store {
            do {
                try store.closeOpenSessions(at: Date())
                refreshSavedUsage(at: Date(), from: store)
                RoundtripDiagnostics.persistence.info("Local usage database opened")
            } catch {
                markUsageStale(error)
            }
        } else {
            RoundtripDiagnostics.persistence.error("Local usage database unavailable; monitoring will remain in memory")
        }

        self.sampleProvider.onSample = { [weak self] sample in
            self?.consume(sample)
        }
        self.sampleProvider.start()
    }

    func selectPeriod(_ preset: UsagePeriod) {
        selectRange(UsageSelection(preset: preset, calendar: calendar))
    }

    func selectRange(_ period: UsageSelection) {
        guard status.selectedPeriod != period else { return }
        RoundtripDiagnostics.ui.info("Selected overview period \(period.unit.rawValue, privacy: .public)")
        status.selectedPeriod = period
        status.selectedChange = nil
        status.selectedInterval = nil
        status.selectedSummary = UsageSummary()
        status.selectedChartPoints = []
        status.networks = []
        status.overviewUsageAvailable = false
        refresh()
    }

    func refresh() {
        if let store {
            refreshSavedUsage(at: Date(), from: store)
        } else {
            prepareLiveDay(at: Date())
            updateLiveOverview()
        }
    }

    func updateSamplingInterval(_ interval: TimeInterval) {
        sampleProvider.updateSamplingInterval(interval)
    }

    var databaseURL: URL? { store?.databaseURL }

    func storageInfo() -> UsageStore.StorageInfo? {
        try? store?.storageInfo()
    }

    func clearHistory() -> Bool {
        guard let store else { return false }

        do {
            try store.clearHistory()
        } catch {
            RoundtripDiagnostics.persistence.error("Could not clear usage history: \(error.localizedDescription, privacy: .private)")
            return false
        }

        // The next sample starts a new session and establishes a fresh counter baseline.
        pendingSamples.removeAll()
        accountingEngine = UsageAccountingEngine()
        status = NetworkStatus(
            connection: status.connection,
            lastSampleDate: status.lastSampleDate,
            selectedPeriod: status.selectedPeriod,
            storage: .stale(lastUpdated: nil),
            locationPermissionDenied: status.locationPermissionDenied
        )
        refreshSavedUsage(at: Date(), from: store)
        RoundtripDiagnostics.persistence.info("Cleared local usage history")
        return true
    }

    func resetToday() -> Bool {
        let now = Date()
        do {
            if let store {
                try savePendingSamples(to: store)
                let interval = UsageAggregator.range(for: .today, now: now, calendar: calendar)
                try store.clearUsage(in: interval)
                discardResetUsage(in: interval, at: now)
                refreshSavedUsage(at: now, from: store)
            } else {
                liveDayStart = nil
                prepareLiveDay(at: now)
                updateLiveOverview()
            }
            RoundtripDiagnostics.persistence.info("Reset usage buckets for the current local calendar day")
            return true
        } catch {
            markUsageStale(error, at: now)
            return false
        }
    }

    func selectNetworkRange(_ period: UsageSelection) {
        applyNetworkFilter(.period(period))
    }

    func applyNetworkFilter(_ filter: NetworkDateFilter) {
        guard status.networkFilter != filter else { return }
        status.networkFilter = filter
        status.networkInterval = nil
        status.networkList = []
        refresh()
    }

    func selectNetwork(_ connection: NetworkConnection, period: UsageSelection? = .today) {
        selectNetwork(connection, filter: period.map(NetworkDateFilter.period) ?? .allTime)
    }

    func selectNetwork(_ connection: NetworkConnection, filter: NetworkDateFilter) {
        RoundtripDiagnostics.ui.info("Opened network detail for interface \(connection.interfaceName, privacy: .public)")
        status.selectedNetwork = connection
        status.detailFilter = filter
        status.detailSessionCount = 0
        status.detailLifetimeSessions = 0
        status.detailFirstSeen = nil
        status.detailAverageSession = nil
        clearDetailUsage()
        refresh()
    }

    func selectDetailPeriod(_ preset: UsagePeriod) {
        selectDetailRange(UsageSelection(preset: preset, calendar: calendar))
    }

    func selectDetailRange(_ period: UsageSelection) {
        guard status.detailFilter != .period(period) else { return }
        RoundtripDiagnostics.ui.info("Selected network detail period \(period.unit.rawValue, privacy: .public)")
        status.detailFilter = .period(period)
        clearDetailUsage()
        refresh()
    }

    private func clearDetailUsage() {
        status.detailChange = nil
        status.detailLatestActivity = nil
        status.detailInterval = nil
        status.detailSummary = UsageSummary()
        status.detailChartPoints = []
        status.detailUsageAvailable = false
    }

    private func consume(_ sample: NetworkSample) {
        let event = accountingEngine.process(sample)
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
        status.rate = accountingEngine.rate
        status.lastSampleDate = sample.date
        status.didResetBaseline = event.resetBaseline
        status.locationPermissionDenied = sampleProvider.locationPermissionDenied

        if let store {
            pendingSamples.append(
                PendingSample(
                    event: event,
                    observedAt: sample.date,
                    bucketStart: UsageAggregator.bucketStart(for: sample.date, calendar: calendar)
                )
            )
            refreshSavedUsage(at: sample.date, from: store)
        } else {
            prepareLiveDay(at: sample.date)
            status.today.add(event.delta)
            if let hour = calendar.dateInterval(of: .hour, for: sample.date)?.start,
               let index = status.todayChartPoints.firstIndex(where: { $0.date == hour }) {
                var summary = status.todayChartPoints[index].summary
                summary.add(event.delta)
                status.todayChartPoints[index] = UsageChartPoint(date: hour, summary: summary)
            }
            updateLiveOverview()
        }
    }

    private func prepareLiveDay(at date: Date) {
        let interval = UsageAggregator.range(for: .today, now: date, calendar: calendar)
        guard liveDayStart != interval.start else { return }
        liveDayStart = interval.start
        status.today = UsageSummary()
        status.todayChartPoints = UsageAggregator.hourlyChartPoints(from: [], in: interval, calendar: calendar)
        status.todayUsageAvailable = true
    }

    private func updateLiveOverview() {
        let showsToday = status.selectedPeriod == .today && status.todayUsageAvailable
        status.selectedInterval = showsToday ? liveDayStart.flatMap { calendar.dateInterval(of: .day, for: $0) } : nil
        status.overviewUsageAvailable = showsToday
        status.selectedSummary = showsToday ? status.today : UsageSummary()
        status.selectedChartPoints = showsToday ? status.todayChartPoints : []
    }

    private func savePendingSamples(to store: UsageStore) throws {
        var savedCount = 0
        defer { pendingSamples.removeFirst(savedCount) }
        for sample in pendingSamples {
            try store.record(event: sample.event, observedAt: sample.observedAt, bucketStart: sample.bucketStart)
            savedCount += 1
        }
    }

    private func refreshSavedUsage(at date: Date, from store: UsageStore) {
        do {
            try savePendingSamples(to: store)
            var snapshot = status
            snapshot.periodReferenceDate = date
            let today = UsageAggregator.range(for: .today, now: date, calendar: calendar)
            snapshot.today = try store.summary(in: today)
            snapshot.todayChartPoints = try store.hourlyChartPoints(in: today, calendar: calendar)
            snapshot.todayUsageAvailable = true
            snapshot.latestActivity = try store.latestActivity(through: date)

            let period = snapshot.selectedPeriod
            let interval = period == .today ? today : period.interval(at: date, calendar: calendar)
            snapshot.selectedInterval = interval
            if period == .today {
                snapshot.selectedSummary = snapshot.today
                snapshot.selectedChartPoints = snapshot.todayChartPoints
            } else {
                snapshot.selectedSummary = try store.summary(in: interval)
                snapshot.selectedChartPoints = try store.chartPoints(
                    in: interval, granularity: period.unit.granularity, calendar: calendar
                )
            }
            snapshot.networks = try store.networkUsages(in: interval)
            snapshot.selectedChange = try UsageComparison(
                interval: interval, unit: period.unit, now: date, calendar: calendar
            ).flatMap { try store.relativeChange($0) }
            snapshot.overviewUsageAvailable = true

            let scope = snapshot.networkFilter.interval(at: date, calendar: calendar)
            snapshot.networkInterval = scope
            snapshot.networkList = try store.networkHistory(in: scope).map {
                NetworkListRow(usage: $0.usage, sessionCount: $0.sessions, lastSeen: $0.lastSeen)
            }
            try loadNetworkDetail(into: &snapshot, from: store, at: date)
            snapshot.storage = .saved(updatedAt: date)
            status = snapshot
        } catch {
            markUsageStale(error, at: date)
        }
    }

    private func loadNetworkDetail(
        into snapshot: inout NetworkStatus,
        from store: UsageStore,
        at date: Date
    ) throws {
        guard let connection = snapshot.selectedNetwork else { return }
        let period = snapshot.detailPeriod
        let scope = snapshot.detailFilter.interval(at: date, calendar: calendar)
        snapshot.detailInterval = scope
        snapshot.detailSummary = try store.summary(in: scope, networkIdentifier: connection.id)
        snapshot.detailChartDay = nil
        var chartRange = scope
        if snapshot.detailAllTime {
            chartRange = UsageSelection.today.interval(at: date, calendar: calendar)
        } else if calendar.dateComponents([.day], from: scope.start, to: scope.end).day ?? 0 > 31 {
            // Avoid loading years of minute samples for a single chart.
            let latest = try store.latestActivity(through: min(date, scope.end.addingTimeInterval(-1)),
                                                  networkIdentifier: connection.id)
            let day = max(scope.start, latest ?? scope.start)
            snapshot.detailChartDay = day
            chartRange = calendar.dateInterval(of: .day, for: day) ?? scope
        }
        snapshot.detailGranularity = calendar.isDate(chartRange.start, inSameDayAs: chartRange.end.addingTimeInterval(-1))
            ? .hourly : .daily
        snapshot.detailChartPoints = try store.chartPoints(
            in: chartRange, networkIdentifier: connection.id,
            granularity: snapshot.detailGranularity, calendar: calendar
        )
        snapshot.detailLatestActivity = !snapshot.detailChartPoints.contains { $0.hasMeasurement }
            ? try store.latestActivity(through: date, networkIdentifier: connection.id) : nil
        snapshot.detailChange = snapshot.detailFilter.calendarPeriod == nil ? nil : try UsageComparison(
            interval: scope, unit: period.unit, now: date, calendar: calendar
        ).flatMap { try store.relativeChange($0, networkIdentifier: connection.id) }
        snapshot.detailUsageAvailable = true
        let networkSessions = try store.sessions(networkIdentifier: connection.id)
        snapshot.detailLifetimeSessions = networkSessions.count
        snapshot.detailSessionCount = networkSessions.filter {
            $0.startedAt < scope.end && ($0.endedAt ?? .distantFuture) > scope.start
        }.count
        snapshot.detailFirstSeen = networkSessions.map(\.startedAt).min()
        snapshot.detailAverageSession = networkSessions.isEmpty ? nil : networkSessions.reduce(0) { sum, session in
            sum + (session.endedAt ?? date).timeIntervalSince(session.startedAt)
        } / Double(networkSessions.count)
    }

    private func discardResetUsage(in today: DateInterval, at date: Date) {
        status.today = UsageSummary()
        status.todayChartPoints = UsageAggregator.hourlyChartPoints(from: [], in: today, calendar: calendar)
        status.latestActivity = nil
        // Cached summaries that include today are no longer valid, even if rereading SQLite fails.
        func includesClearedUsage(_ period: UsageSelection) -> Bool {
            let interval = period.interval(at: date, calendar: calendar)
            return interval.start < today.end && today.start < interval.end
        }
        if includesClearedUsage(status.selectedPeriod) {
            status.selectedSummary = UsageSummary()
            status.selectedChartPoints = []
            status.networks = []
            status.overviewUsageAvailable = false
        }
        if status.detailFilter.interval(at: date, calendar: calendar).intersects(today) {
            clearDetailUsage()
        }
        status.networkList = []
    }

    private func markUsageStale(_ error: Error, at date: Date = Date()) {
        let lastUpdated = status.storage.lastUpdated
        var snapshot = status
        snapshot.periodReferenceDate = date
        snapshot.storage = .stale(lastUpdated: lastUpdated)
        snapshot.selectedChange = nil
        snapshot.detailChange = nil
        // Compare against the actual saved boundaries, including the previous time zone.
        let today = UsageSelection.today.interval(at: date, calendar: calendar)
        if snapshot.todayChartPoints.first?.date != today.start {
            snapshot.todayUsageAvailable = false
            snapshot.today = UsageSummary()
            snapshot.todayChartPoints = []
        }
        if snapshot.selectedInterval != snapshot.selectedPeriod.interval(at: date, calendar: calendar) {
            snapshot.overviewUsageAvailable = false
        }
        if snapshot.networkInterval != snapshot.networkFilter.interval(at: date, calendar: calendar) {
            snapshot.networkList = []
        }
        if snapshot.detailInterval != snapshot.detailFilter.interval(at: date, calendar: calendar) {
            snapshot.detailUsageAvailable = false
        }
        status = snapshot
        RoundtripDiagnostics.persistence.error("Could not update usage history: \(error.localizedDescription, privacy: .private)")
    }
}
