import Foundation

enum AppPreferences {
    static var statsRolloverDay: Int {
        UserDefaults.standard.string(forKey: "resetCycle") == "15th of month" ? 15 : 1
    }

    static var pauseOnHotspot: Bool {
        UserDefaults.standard.bool(forKey: "pauseOnHotspot")
    }

    static var ignoreLocalTraffic: Bool {
        UserDefaults.standard.bool(forKey: "ignoreLocalTraffic")
    }

    static var dataLimitWarning: Bool {
        UserDefaults.standard.bool(forKey: "dataLimitWarning")
    }

    static var warnAtPercent: Int {
        let key = UserDefaults.standard.string(forKey: "warnAt") ?? "80% of limit"
        let digits = key.filter(\.isNumber)
        return Int(digits) ?? 80
    }

    static var defaultLimitBytes: UInt64? {
        limitBytes(
            valueKey: "defaultDataLimit",
            unitKey: "defaultDataLimitUnit",
            enabled: true
        )
    }

    static func limitBytes(for networkIdentifier: String) -> UInt64? {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "networkDataLimit.\(networkIdentifier).enabled") {
            return limitBytes(
                valueKey: "networkDataLimit.\(networkIdentifier).value",
                unitKey: "networkDataLimit.\(networkIdentifier).unit",
                enabled: true
            )
        }
        return defaultLimitBytes
    }

    private static func limitBytes(
        valueKey: String,
        unitKey: String,
        enabled: Bool
    ) -> UInt64? {
        guard enabled,
              let rawValue = UserDefaults.standard.string(forKey: valueKey),
              let value = Double(rawValue), value > 0 else {
            return nil
        }
        let multiplier: Double
        switch UserDefaults.standard.string(forKey: unitKey) ?? "GB" {
        case "MB": multiplier = 1_000_000
        case "TB": multiplier = 1_000_000_000_000
        default: multiplier = 1_000_000_000
        }
        return UInt64(value * multiplier)
    }
}
