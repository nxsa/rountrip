import Foundation
import XCTest
@testable import RoundtripCore

final class ReliabilityScenarioTests: XCTestCase {
    func testAppRestartTreatsFirstSampleAsANewBaseline() {
        let connection = NetworkConnection(
            identifier: "en0:WiFi A",
            displayName: "WiFi A",
            interfaceName: "en0"
        )
        var firstRun = UsageAccountingEngine()
        _ = firstRun.process(sample(at: 0, connection: connection, received: 10_000, sent: 1_000))

        var restartedRun = UsageAccountingEngine()
        let firstSampleAfterRestart = restartedRun.process(sample(
            at: 300,
            connection: connection,
            received: 12_000,
            sent: 1_200
        ))

        XCTAssertTrue(firstSampleAfterRestart.startedNewSession)
        XCTAssertEqual(firstSampleAfterRestart.delta, .zero)
    }

    func testSleepWakeDoesNotBridgeUnknownUsage() {
        let connection = NetworkConnection(
            identifier: "en0:WiFi A",
            displayName: "WiFi A",
            interfaceName: "en0"
        )
        var engine = UsageAccountingEngine()

        _ = engine.process(sample(at: 0, connection: connection, received: 100, sent: 10))
        _ = engine.process(sample(at: 10, connection: connection, received: 150, sent: 20))
        let sleep = engine.process(NetworkSample(
            date: Date(timeIntervalSince1970: 20),
            connection: nil,
            counters: nil
        ))
        let wake = engine.process(sample(at: 3_600, connection: connection, received: 9_000, sent: 900))

        XCTAssertEqual(sleep.completedSession?.totalBytes, 60)
        XCTAssertTrue(wake.startedNewSession)
        XCTAssertEqual(wake.delta, .zero)
    }

    func testEthernetAndVPNInterfacesCreateSeparateSessions() {
        let ethernet = NetworkConnection(
            identifier: "en1:Ethernet",
            displayName: "Ethernet",
            interfaceName: "en1"
        )
        let vpn = NetworkConnection(
            identifier: "utun4:VPN",
            displayName: "VPN",
            interfaceName: "utun4"
        )
        var engine = UsageAccountingEngine()

        _ = engine.process(sample(at: 0, connection: ethernet, received: 100, sent: 10))
        _ = engine.process(sample(at: 10, connection: ethernet, received: 200, sent: 20))
        let vpnTransition = engine.process(sample(at: 20, connection: vpn, received: 1, sent: 1))
        let vpnUsage = engine.process(sample(at: 30, connection: vpn, received: 26, sent: 6))

        XCTAssertEqual(vpnTransition.completedSession?.connection.interfaceName, "en1")
        XCTAssertEqual(vpnTransition.completedSession?.totalBytes, 110)
        XCTAssertEqual(vpnUsage.delta, InterfaceCounters(receivedBytes: 25, sentBytes: 5))
        XCTAssertEqual(vpnUsage.activeSession?.connection.interfaceName, "utun4")
    }

    func testLongTransferUsesUnsignedCounterDeltas() {
        let connection = NetworkConnection(
            identifier: "en0:WiFi A",
            displayName: "WiFi A",
            interfaceName: "en0"
        )
        let baseline = UInt64.max - 1_000
        var engine = UsageAccountingEngine()

        _ = engine.process(sample(at: 0, connection: connection, received: baseline, sent: baseline))
        let transfer = engine.process(sample(
            at: 10,
            connection: connection,
            received: baseline + 800,
            sent: baseline + 600
        ))

        XCTAssertEqual(transfer.delta, InterfaceCounters(receivedBytes: 800, sentBytes: 600))
        XCTAssertEqual(transfer.activeSession?.totalBytes, 1_400)
    }

    private func sample(
        at seconds: TimeInterval,
        connection: NetworkConnection,
        received: UInt64,
        sent: UInt64
    ) -> NetworkSample {
        NetworkSample(
            date: Date(timeIntervalSince1970: seconds),
            connection: connection,
            counters: InterfaceCounters(receivedBytes: received, sentBytes: sent)
        )
    }
}
