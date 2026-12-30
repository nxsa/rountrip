import Foundation
import RoundtripCore

#if DEBUG

@MainActor
final class PreviewNetworkSampleProvider: NetworkSampleProviding {
    var onSample: ((NetworkSample) -> Void)?
    var locationPermissionDenied = false

    func start() {}
    func stop() {}
}

@MainActor
extension AppState {
    static func makePreview() -> AppState {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("roundtrip-preview.db")
        try? FileManager.default.removeItem(at: url)
        let store = try? UsageStore(databaseURL: url)
        seedPreviewData(into: store)
        return AppState(sampleProvider: PreviewNetworkSampleProvider(), store: store)
    }

    private static func seedPreviewData(into store: UsageStore?) {
        guard let store else { return }
        let wifi = NetworkConnection(
            identifier: "wifi:ssid:Studio 5G",
            displayName: "Studio 5G",
            interfaceName: "en0"
        )
        let ethernet = NetworkConnection(
            identifier: "interface:en5",
            displayName: "Ethernet",
            interfaceName: "en5",
            networkNameAvailable: false
        )
        let now = Date()
        let calendar = Calendar.current
        let wifiSamples: [(received: UInt64, sent: UInt64, minutesAgo: Int)] = [
            (1_240_000_000, 96_000_000, 55),
            (640_000_000, 41_000_000, 40),
            (2_100_000_000, 180_000_000, 25),
            (380_000_000, 22_000_000, 10),
        ]
        let ethernetSamples: [(received: UInt64, sent: UInt64, minutesAgo: Int)] = [
            (3_400_000_000, 410_000_000, 50),
            (1_900_000_000, 260_000_000, 20),
        ]

        for sample in wifiSamples {
            record(sample, on: wifi, in: store, at: now, using: calendar)
        }
        for sample in ethernetSamples {
            record(sample, on: ethernet, in: store, at: now, using: calendar)
        }
    }

    private static func record(
        _ sample: (received: UInt64, sent: UInt64, minutesAgo: Int),
        on connection: NetworkConnection,
        in store: UsageStore,
        at now: Date,
        using calendar: Calendar
    ) {
        let bucketStart = calendar.date(byAdding: .minute, value: -sample.minutesAgo, to: now) ?? now
        let session = UsageSession(connection: connection, startedAt: bucketStart)
        let event = AccountingEvent(
            delta: InterfaceCounters(receivedBytes: sample.received, sentBytes: sample.sent),
            activeSession: session
        )
        try? store.record(event: event, observedAt: now, bucketStart: bucketStart)
    }
}

#endif
