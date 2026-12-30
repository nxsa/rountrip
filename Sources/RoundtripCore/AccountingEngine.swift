import Foundation

public struct TransferRate: Equatable, Sendable {
    public let download: Double
    public let upload: Double
    public var combined: Double { download + upload }

    init(delta: InterfaceCounters, elapsed: TimeInterval) {
        download = Double(delta.receivedBytes) / elapsed
        upload = Double(delta.sentBytes) / elapsed
    }
}

public struct UsageAccountingEngine: Sendable {
    /// Allow scheduling jitter up to twice the longest supported interval.
    static let maximumSampleGap: TimeInterval = 30

    public private(set) var activeSession: UsageSession?
    public private(set) var rate: TransferRate?
    private var previousDate: Date?
    private var previousCounters: InterfaceCounters?

    public init() {}

    public mutating func process(_ sample: NetworkSample) -> AccountingEvent {
        rate = nil
        defer { previousDate = previousCounters == nil ? nil : sample.date }
        guard let connection = sample.connection, let counters = sample.counters else {
            let completedSession = closeActiveSession(at: sample.date)
            previousCounters = nil
            return AccountingEvent(completedSession: completedSession)
        }

        if activeSession?.connection != connection {
            let completedSession = closeActiveSession(at: sample.date)
            activeSession = UsageSession(connection: connection, startedAt: sample.date)
            previousCounters = counters
            return AccountingEvent(
                completedSession: completedSession,
                activeSession: activeSession,
                startedNewSession: true
            )
        }

        guard let previousCounters else {
            self.previousCounters = counters
            return AccountingEvent(activeSession: activeSession)
        }

        guard counters.receivedBytes >= previousCounters.receivedBytes,
              counters.sentBytes >= previousCounters.sentBytes else {
            self.previousCounters = counters
            return AccountingEvent(activeSession: activeSession, resetBaseline: true)
        }

        let delta = InterfaceCounters(
            receivedBytes: counters.receivedBytes - previousCounters.receivedBytes,
            sentBytes: counters.sentBytes - previousCounters.sentBytes
        )
        self.previousCounters = counters

        // A delayed sample still contributes to history, but isn't a live rate.
        if let previousDate {
            let elapsed = sample.date.timeIntervalSince(previousDate)
            if elapsed > 0, elapsed <= Self.maximumSampleGap {
                rate = TransferRate(delta: delta, elapsed: elapsed)
            }
        }
        activeSession?.add(downloaded: delta.receivedBytes, uploaded: delta.sentBytes)
        return AccountingEvent(delta: delta, activeSession: activeSession)
    }

    private mutating func closeActiveSession(at date: Date) -> UsageSession? {
        guard var session = activeSession else { return nil }
        session.end(at: date)
        activeSession = nil
        return session
    }
}
