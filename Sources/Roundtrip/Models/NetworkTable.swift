import Foundation
import RoundtripCore

extension NetworkListRow {
    var name: String { usage.connection.displayName }
    var seen: Date { lastSeen ?? .distantPast }
    var download: UInt64 { usage.summary.downloadedBytes }
    var upload: UInt64 { usage.summary.uploadedBytes }
    var total: UInt64 { usage.summary.totalBytes }

    var copySummary: String {
        "\(name) (\(usage.connection.interfaceName)) · \(sessionCount) sessions · Download \(UsagePlot.bytes(download)) · Upload \(UsagePlot.bytes(upload)) · Total \(UsagePlot.bytes(total))"
    }

    static func displayed(_ rows: [Self], search: String, sort: [KeyPathComparator<Self>]) -> [Self] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = query.isEmpty ? rows : rows.filter {
            $0.name.localizedStandardContains(query) ||
            $0.usage.connection.interfaceName.localizedStandardContains(query) ||
            $0.usage.connection.icon.label.localizedStandardContains(query)
        }
        return matches.sorted { lhs, rhs in
            for comparator in sort {
                let result = comparator.compare(lhs, rhs)
                if result != .orderedSame { return result == .orderedAscending }
            }
            return lhs.id < rhs.id
        }
    }
}

enum NetworkSort: String, CaseIterable {
    case name, seen, sessions, download, upload, total

    var comparator: KeyPathComparator<NetworkListRow> {
        switch self {
        case .name: KeyPathComparator(\.name)
        case .seen: KeyPathComparator(\.seen)
        case .sessions: KeyPathComparator(\.sessionCount)
        case .download: KeyPathComparator(\.download)
        case .upload: KeyPathComparator(\.upload)
        case .total: KeyPathComparator(\.total)
        }
    }

    static func restore(_ preference: String) -> [KeyPathComparator<NetworkListRow>] {
        let parts = preference.split(separator: ".")
        guard parts.count == 2, let column = Self(rawValue: String(parts[0])) else {
            return [KeyPathComparator(\.total, order: .reverse)]
        }
        var sort = column.comparator
        sort.order = parts[1] == "asc" ? .forward : .reverse
        return [sort]
    }

    static func preference(_ sort: KeyPathComparator<NetworkListRow>) -> String {
        let column = allCases.first { $0.comparator.keyPath == sort.keyPath } ?? .total
        return column.rawValue + (sort.order == .forward ? ".asc" : ".desc")
    }
}
