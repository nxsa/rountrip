import Foundation

public enum UsageExport {
    public static func interval(from start: Date, through end: Date, calendar: Calendar = .current) -> DateInterval? {
        let first = calendar.startOfDay(for: start)
        guard let last = calendar.dateInterval(of: .day, for: end), first < last.end else { return nil }
        return DateInterval(start: first, end: last.end)
    }

    public static func write(databaseURL: URL, interval: DateInterval, destination: URL?) async throws {
        guard let destination else { return }
        try Task.checkCancellation()
        guard destination.resolvingSymlinksInPath() != databaseURL.resolvingSymlinksInPath() else {
            throw CocoaError(.fileWriteNoPermission)
        }
        let database = try SQLiteDatabase(url: databaseURL, readOnly: true)
        let formatter = ISO8601DateFormatter()
        var csv = "interval_start_utc,interval_end_utc,network,download_bytes,upload_bytes\r\n"
        try database.query("""
            SELECT b.started_at, n.display_name, b.downloaded_bytes, b.uploaded_bytes
            FROM usage_buckets b JOIN networks n ON n.id = b.network_id
            WHERE b.started_at >= ? AND b.started_at < ?
            ORDER BY b.started_at, n.id
            """, values: [.real(interval.start.timeIntervalSince1970), .real(interval.end.timeIntervalSince1970)]) { row in
            try Task.checkCancellation()
            let start = Date(timeIntervalSince1970: row.real(at: 0))
            let end = start.addingTimeInterval(60)
            csv += "\(formatter.string(from: start)),\(formatter.string(from: end)),"
            csv += "\(networkField(row.text(at: 1) ?? "")),\(row.integer(at: 2)),\(row.integer(at: 3))\r\n"
        }
        try Task.checkCancellation()
        try Data(csv.utf8).write(to: destination, options: .atomic)
    }

    static func networkField(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        let prefix = trimmed.first.map { "=+-@＝＋－＠".contains($0) } == true ? "'" : ""
        return "\"" + prefix + name.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
