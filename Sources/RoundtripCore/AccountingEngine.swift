import Foundation

public struct UsageAccountingEngine: Sendable {
    public private(set) var activeSession: UsageSession?

    private var previousCounters: InterfaceCounters?

    public init() {}

    public mutating func process(_ sample: NetworkSample) -> AccountingEvent {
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
