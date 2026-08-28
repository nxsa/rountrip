import Foundation

public final class UsageStore {
    public static var defaultDatabaseURL: URL {
        let applicationSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        return applicationSupport
            .appendingPathComponent("Roundtrip", isDirectory: true)
            .appendingPathComponent("roundtrip.sqlite")
    }

    private let database: SQLiteDatabase

    public init(databaseURL: URL) throws {
        database = try SQLiteDatabase(url: databaseURL)
        try migrate()
    }

    public func record(
        event: AccountingEvent,
        observedAt: Date,
        bucketStart: Date
    ) throws {
        try database.transaction {
            if let completedSession = event.completedSession {
                try save(session: completedSession, observedAt: observedAt)
            }

            if let activeSession = event.activeSession {
                try save(session: activeSession, observedAt: observedAt)

                if event.delta != .zero {
                    try upsertBucket(
                        networkIdentifier: activeSession.connection.identifier,
                        startedAt: bucketStart,
                        delta: event.delta
                    )
                }
            }
        }
    }

    @discardableResult
    public func closeOpenSessions(at date: Date) throws -> Int {
        try database.execute(
            "UPDATE sessions SET ended_at = ? WHERE ended_at IS NULL",
            values: [.real(date.timeIntervalSince1970)]
        )
        return try openSessionCount()
    }

    public func summary(
        in interval: DateInterval,
        networkIdentifier: String? = nil
    ) throws -> UsageSummary {
        var sql = """
        SELECT COALESCE(SUM(downloaded_bytes), 0), COALESCE(SUM(uploaded_bytes), 0)
        FROM usage_buckets
        WHERE started_at >= ? AND started_at < ?
        """
        var values: [SQLiteValue] = [
            .real(interval.start.timeIntervalSince1970),
            .real(interval.end.timeIntervalSince1970)
        ]

        if let networkIdentifier {
            sql += " AND network_id = ?"
            values.append(.text(networkIdentifier))
        }

        var summary = UsageSummary()
        try database.query(sql, values: values) { row in
            summary = UsageSummary(
                downloadedBytes: UInt64(max(0, row.integer(at: 0))),
                uploadedBytes: UInt64(max(0, row.integer(at: 1)))
            )
        }
        return summary
    }

    public func hasUsage() throws -> Bool {
        var hasUsage = false
        try database.query("SELECT EXISTS(SELECT 1 FROM usage_buckets LIMIT 1)") { row in
            hasUsage = row.integer(at: 0) != 0
        }
        return hasUsage
    }

    public func networkUsages(in interval: DateInterval) throws -> [NetworkUsage] {
        let sql = """
        SELECT n.id, n.display_name, n.interface_name,
               COALESCE(SUM(b.downloaded_bytes), 0),
               COALESCE(SUM(b.uploaded_bytes), 0)
        FROM networks n
        JOIN usage_buckets b ON b.network_id = n.id
        WHERE b.started_at >= ? AND b.started_at < ?
        GROUP BY n.id, n.display_name, n.interface_name
        ORDER BY (SUM(b.downloaded_bytes) + SUM(b.uploaded_bytes)) DESC
        """
        let values: [SQLiteValue] = [
            .real(interval.start.timeIntervalSince1970),
            .real(interval.end.timeIntervalSince1970)
        ]
        var usages: [NetworkUsage] = []

        try database.query(sql, values: values) { row in
            guard let identifier = row.text(at: 0),
                  let displayName = row.text(at: 1),
                  let interfaceName = row.text(at: 2) else { return }
            usages.append(NetworkUsage(
                connection: NetworkConnection(
                    identifier: identifier,
                    displayName: displayName,
                    interfaceName: interfaceName
                ),
                summary: UsageSummary(
                    downloadedBytes: UInt64(max(0, row.integer(at: 3))),
                    uploadedBytes: UInt64(max(0, row.integer(at: 4)))
                )
            ))
        }
        return usages
    }

    public func buckets(in interval: DateInterval) throws -> [UsageBucket] {
        let sql = """
        SELECT id, network_id, started_at, downloaded_bytes, uploaded_bytes
        FROM usage_buckets
        WHERE started_at >= ? AND started_at < ?
        ORDER BY started_at ASC
        """
        let values: [SQLiteValue] = [
            .real(interval.start.timeIntervalSince1970),
            .real(interval.end.timeIntervalSince1970)
        ]
        var buckets: [UsageBucket] = []

        try database.query(sql, values: values) { row in
            guard let idString = row.text(at: 0),
                  let id = UUID(uuidString: idString),
                  let networkIdentifier = row.text(at: 1) else { return }
            buckets.append(UsageBucket(
                id: id,
                networkIdentifier: networkIdentifier,
                startedAt: Date(timeIntervalSince1970: row.real(at: 2)),
                downloadedBytes: UInt64(max(0, row.integer(at: 3))),
                uploadedBytes: UInt64(max(0, row.integer(at: 4)))
            ))
        }
        return buckets
    }

    public func chartPoints(
        in interval: DateInterval,
        networkIdentifier: String,
        granularity: UsageChartGranularity,
        calendar: Calendar = .current
    ) throws -> [UsageChartPoint] {
        UsageAggregator.completeChartPoints(
            from: try buckets(in: interval),
            in: interval,
            networkIdentifier: networkIdentifier,
            granularity: granularity,
            calendar: calendar
        )
    }

    public func hourlyChartPoints(
        in interval: DateInterval,
        networkIdentifier: String? = nil,
        calendar: Calendar = .current
    ) throws -> [UsageChartPoint] {
        UsageAggregator.hourlyChartPoints(
            from: try buckets(in: interval),
            in: interval,
            networkIdentifier: networkIdentifier,
            calendar: calendar
        )
    }

    public func chartPoints(
        in interval: DateInterval,
        granularity: UsageChartGranularity,
        calendar: Calendar = .current
    ) throws -> [UsageChartPoint] {
        UsageAggregator.completeChartPoints(
            from: try buckets(in: interval),
            in: interval,
            granularity: granularity,
            calendar: calendar
        )
    }

    public func sessions() throws -> [UsageSession] {
        let sql = """
        SELECT s.id, n.id, n.display_name, n.interface_name,
               s.started_at, s.ended_at, s.downloaded_bytes, s.uploaded_bytes
        FROM sessions s
        JOIN networks n ON n.id = s.network_id
        ORDER BY s.started_at ASC
        """
        var sessions: [UsageSession] = []

        try database.query(sql) { row in
            guard let idString = row.text(at: 0),
                  let id = UUID(uuidString: idString),
                  let identifier = row.text(at: 1),
                  let displayName = row.text(at: 2),
                  let interfaceName = row.text(at: 3) else { return }
            let endedAt = row.text(at: 5).map { _ in Date(timeIntervalSince1970: row.real(at: 5)) }
            sessions.append(UsageSession(
                id: id,
                connection: NetworkConnection(
                    identifier: identifier,
                    displayName: displayName,
                    interfaceName: interfaceName
                ),
                startedAt: Date(timeIntervalSince1970: row.real(at: 4)),
                endedAt: endedAt,
                downloadedBytes: UInt64(max(0, row.integer(at: 6))),
                uploadedBytes: UInt64(max(0, row.integer(at: 7)))
            ))
        }
        return sessions
    }

    public func clearHistory() throws {
        try database.transaction {
            try database.execute("DELETE FROM usage_buckets")
            try database.execute("DELETE FROM sessions")
            try database.execute("DELETE FROM networks")
        }
    }

    /// Removes usage buckets for one calendar interval while preserving all older history.
    /// Session rows remain intact so an active connection can continue across the reset.
    public func clearUsage(in interval: DateInterval) throws {
        try database.execute(
            "DELETE FROM usage_buckets WHERE started_at >= ? AND started_at < ?",
            values: [
                .real(interval.start.timeIntervalSince1970),
                .real(interval.end.timeIntervalSince1970)
            ]
        )
    }

    private func migrate() throws {
        try database.execute("CREATE TABLE IF NOT EXISTS schema_migrations (version INTEGER PRIMARY KEY)")

        var currentVersion = 0
        try database.query("SELECT COALESCE(MAX(version), 0) FROM schema_migrations") { row in
            currentVersion = Int(row.integer(at: 0))
        }

        guard currentVersion < 1 else { return }

        try database.transaction {
            try database.execute("""
            CREATE TABLE networks (
                id TEXT PRIMARY KEY,
                display_name TEXT NOT NULL,
                interface_name TEXT NOT NULL,
                first_seen REAL NOT NULL,
                last_seen REAL NOT NULL
            )
            """)
            try database.execute("""
            CREATE TABLE sessions (
                id TEXT PRIMARY KEY,
                network_id TEXT NOT NULL REFERENCES networks(id),
                started_at REAL NOT NULL,
                ended_at REAL,
                downloaded_bytes INTEGER NOT NULL,
                uploaded_bytes INTEGER NOT NULL
            )
            """)
            try database.execute("""
            CREATE TABLE usage_buckets (
                id TEXT PRIMARY KEY,
                network_id TEXT NOT NULL REFERENCES networks(id),
                started_at REAL NOT NULL,
                downloaded_bytes INTEGER NOT NULL,
                uploaded_bytes INTEGER NOT NULL,
                UNIQUE(network_id, started_at)
            )
            """)
            try database.execute("CREATE INDEX sessions_started_at ON sessions(started_at)")
            try database.execute("CREATE INDEX usage_buckets_started_at ON usage_buckets(started_at)")
            try database.execute("INSERT INTO schema_migrations(version) VALUES (1)")
        }
    }

    private func save(session: UsageSession, observedAt: Date) throws {
        let lastSeen = session.endedAt ?? observedAt
        try database.execute("""
        INSERT INTO networks(id, display_name, interface_name, first_seen, last_seen)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            display_name = excluded.display_name,
            interface_name = excluded.interface_name,
            first_seen = MIN(networks.first_seen, excluded.first_seen),
            last_seen = MAX(networks.last_seen, excluded.last_seen)
        """, values: [
            .text(session.connection.identifier),
            .text(session.connection.displayName),
            .text(session.connection.interfaceName),
            .real(session.startedAt.timeIntervalSince1970),
            .real(lastSeen.timeIntervalSince1970)
        ])

        try database.execute("""
        INSERT INTO sessions(id, network_id, started_at, ended_at, downloaded_bytes, uploaded_bytes)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            network_id = excluded.network_id,
            started_at = excluded.started_at,
            ended_at = excluded.ended_at,
            downloaded_bytes = excluded.downloaded_bytes,
            uploaded_bytes = excluded.uploaded_bytes
        """, values: [
            .text(session.id.uuidString),
            .text(session.connection.identifier),
            .real(session.startedAt.timeIntervalSince1970),
            session.endedAt.map { .real($0.timeIntervalSince1970) } ?? .null,
            .integer(Int64(clamping: session.downloadedBytes)),
            .integer(Int64(clamping: session.uploadedBytes))
        ])
    }

    private func upsertBucket(
        networkIdentifier: String,
        startedAt: Date,
        delta: InterfaceCounters
    ) throws {
        try database.execute("""
        INSERT INTO usage_buckets(id, network_id, started_at, downloaded_bytes, uploaded_bytes)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(network_id, started_at) DO UPDATE SET
            downloaded_bytes = usage_buckets.downloaded_bytes + excluded.downloaded_bytes,
            uploaded_bytes = usage_buckets.uploaded_bytes + excluded.uploaded_bytes
        """, values: [
            .text(UUID().uuidString),
            .text(networkIdentifier),
            .real(startedAt.timeIntervalSince1970),
            .integer(Int64(clamping: delta.receivedBytes)),
            .integer(Int64(clamping: delta.sentBytes))
        ])
    }

    private func openSessionCount() throws -> Int {
        var count = 0
        try database.query("SELECT COUNT(*) FROM sessions WHERE ended_at IS NULL") { row in
            count = Int(row.integer(at: 0))
        }
        return count
    }
}
