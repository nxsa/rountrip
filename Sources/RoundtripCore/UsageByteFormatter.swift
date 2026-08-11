import Foundation

public enum UsageByteFormatter {
    public static func string(from bytes: UInt64) -> String {
        let safeBytes = min(bytes, UInt64(Int64.max))
        let formatter = Foundation.ByteCountFormatter()
        formatter.countStyle = .binary
        formatter.includesCount = true
        formatter.includesUnit = true
        return formatter.string(fromByteCount: Int64(safeBytes))
    }
}
