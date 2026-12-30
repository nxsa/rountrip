import Foundation
import RoundtripCore

enum TrafficFilter: String, CaseIterable {
    case both = "Both"
    case download = "Download"
    case upload = "Upload"

    func bytes(_ point: UsageChartPoint) -> UInt64 {
        switch self {
        case .both: point.summary.totalBytes
        case .download: point.summary.downloadedBytes
        case .upload: point.summary.uploadedBytes
        }
    }
}

/// All renderers use the same time slots. Only elapsed slots can be inspected.
struct UsagePlot {
    let points: [UsageChartPoint]
    let granularity: UsageChartGranularity
    let filter: TrafficFilter
    let now: Date
    var calendar = Calendar.current

    var elapsed: ArraySlice<UsageChartPoint> { points.prefix { $0.date <= now } }
    var measured: [UsageChartPoint] { elapsed.filter(\.hasMeasurement) }
    var busiest: UsageChartPoint? { measured.max { filter.bytes($0) < filter.bytes($1) } }
    var peak: UInt64 { busiest.map(filter.bytes) ?? 0 }

    var currentPosition: Double? {
        guard let index = elapsed.indices.last else { return nil }
        let component: Calendar.Component = switch granularity {
        case .hourly: .hour
        case .daily: .day
        case .weekly: .weekOfYear
        }
        guard let end = calendar.date(byAdding: component, value: 1, to: points[index].date),
              now < end else { return nil }
        let start = points[index].date
        return Double(index) + now.timeIntervalSince(start) / end.timeIntervalSince(start)
    }

    var currentIndex: Int? { currentPosition.map { Int($0) } }

    func index(of date: Date?) -> Int? {
        elapsed.firstIndex { $0.date == date }
    }

    func date(at fraction: Double) -> Date? {
        guard (0...1).contains(fraction), !points.isEmpty else { return nil }
        let index = min(Int(fraction * Double(points.count)), points.count - 1)
        return elapsed.indices.contains(index) ? points[index].date : nil
    }

    func move(from date: Date?, by offset: Int) -> Date? {
        guard !elapsed.isEmpty else { return nil }
        guard let index = index(of: date) else { return measured.first?.date ?? elapsed.first?.date }
        return points[min(max(index + offset, 0), elapsed.count - 1)].date
    }

    func intervalLabel(_ point: UsageChartPoint) -> String {
        guard granularity == .hourly else { return point.date.formatted(.dateTime.weekday(.abbreviated).month().day()) }
        let start = point.date
        let end = start.addingTimeInterval(3600)
        var format = Date.FormatStyle.dateTime.hour().minute()
        format.timeZone = calendar.timeZone
        let repeated = [-3600.0, 3600.0].contains { offset in
            calendar.component(.hour, from: start.addingTimeInterval(offset)) == calendar.component(.hour, from: start)
        }
        if repeated {
            format = format.timeZone(.iso8601(.short))
        }
        return start.formatted(format) + "–" + end.formatted(format)
    }

    func reading(_ point: UsageChartPoint, compact: Bool = false) -> String {
        guard point.date <= now else { return "Pending" }
        guard point.hasMeasurement else { return "No recorded usage" }
        let value = Self.bytes(filter.bytes(point))
        guard filter == .both else { return "\(filter.rawValue) \(value)" }
        if compact { return "Total \(value)" }
        return "Total \(value), download \(Self.bytes(point.summary.downloadedBytes)), upload \(Self.bytes(point.summary.uploadedBytes))"
    }

    static func bytes(_ value: UInt64) -> String {
        value == 0 ? "0 B" : UsageByteFormatter.string(from: value)
    }

    var summary: String {
        let name = filter == .both ? "Total traffic" : filter.rawValue
        let samples = measured
        guard let first = samples.first, let last = samples.last, let busiest else {
            return "\(name). No recorded usage."
        }
        let trend = samples.count < 2 ? "One recorded interval" :
            "First recorded interval \(Self.bytes(filter.bytes(first))), last \(Self.bytes(filter.bytes(last)))"
        return "\(name). \(trend). Peak \(Self.bytes(peak)) at \(intervalLabel(busiest))."
    }
}

struct PlotInspection {
    var hover: Date?
    var keyboard: Date?

    func active(pin: Date?) -> Date? { hover ?? keyboard ?? pin }

    mutating func toggle(_ date: Date?, pin: Date?) -> Date? {
        self = PlotInspection()
        return pin == date ? nil : date
    }
}
