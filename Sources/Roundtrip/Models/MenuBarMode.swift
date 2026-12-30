import Foundation
import RoundtripCore

enum MenuBarMode: String, CaseIterable {
    case dailyTotal, download, upload, combined, iconOnly

    static let preferenceKey = "menuBarMode"

    var title: String {
        switch self {
        case .dailyTotal: "Daily total"
        case .download: "Download rate"
        case .upload: "Upload rate"
        case .combined: "Combined rate"
        case .iconOnly: "Icon only"
        }
    }

    var directionSymbol: String? {
        switch self {
        case .dailyTotal, .iconOnly: nil
        case .download: "arrow.down"
        case .upload: "arrow.up"
        case .combined: "arrow.up.arrow.down"
        }
    }

    func display(for status: NetworkStatus) -> MenuBarUsage {
        let speed: Double?
        switch self {
        case .dailyTotal, .iconOnly: return status.menuBarUsage
        case .download: speed = status.rate?.download
        case .upload: speed = status.rate?.upload
        case .combined: speed = status.rate?.combined
        }

        let warning = status.storage.needsAttention && status.lastSampleDate != nil
        let suffix = warning ? ", \(status.menuBarUsage.description)" : ""
        guard let speed else {
            let message = status.lastSampleDate == nil ? "checking connection" :
                (status.connection == nil ? "offline" : "waiting for samples")
            return MenuBarUsage(text: "—", description: "\(title) unavailable, \(message)\(suffix)", warning: warning)
        }
        let text = Self.format(speed)
        return MenuBarUsage(text: text, description: "\(title) \(text)\(suffix)", warning: warning)
    }

    private static func format(_ bytesPerSecond: Double) -> String {
        let units = ["B", "KB", "MB", "GB", "TB", "PB", "EB"]
        var value = bytesPerSecond
        var index = 0
        while value >= 1024, index < units.count - 1 {
            value /= 1024
            index += 1
        }
        let number = value > 0 && value < 0.1 ? "<0.1" : value.formatted(.number.precision(.fractionLength(0...1)))
        return "\(number) \(units[index])/s"
    }
}
