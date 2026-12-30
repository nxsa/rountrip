import Foundation
import XCTest
@testable import RoundtripCore

final class UsageAccountingEngineTests: XCTestCase {
    private let connectionA = NetworkConnection(
        identifier: "en0:WiFi A",
        displayName: "WiFi A",
        interfaceName: "en0"
    )
    private let connectionB = NetworkConnection(
        identifier: "en1:WiFi B",
        displayName: "WiFi B",
        interfaceName: "en1"
    )

    func testFirstSampleEstablishesBaselineAndNextSampleRecordsDelta() {
        var engine = UsageAccountingEngine()

        let first = engine.process(sample(at: 0, connection: connectionA, received: 100, sent: 10))
        let second = engine.process(sample(at: 10, connection: connectionA, received: 150, sent: 25))

        XCTAssertTrue(first.startedNewSession)
        XCTAssertEqual(first.delta, .zero)
        XCTAssertEqual(second.delta, InterfaceCounters(receivedBytes: 50, sentBytes: 15))
        XCTAssertEqual(second.activeSession?.downloadedBytes, 50)
        XCTAssertEqual(second.activeSession?.uploadedBytes, 15)
    }

    func testNetworkTransitionClosesPreviousSessionWithoutCrossAttribution() {
        var engine = UsageAccountingEngine()

        _ = engine.process(sample(at: 0, connection: connectionA, received: 100, sent: 10))
        _ = engine.process(sample(at: 10, connection: connectionA, received: 140, sent: 20))
        let transition = engine.process(sample(at: 20, connection: connectionB, received: 5, sent: 2))

        XCTAssertEqual(transition.delta, .zero)
        XCTAssertEqual(transition.completedSession?.connection, connectionA)
        XCTAssertEqual(transition.completedSession?.downloadedBytes, 40)
        XCTAssertEqual(transition.completedSession?.uploadedBytes, 10)
        XCTAssertEqual(transition.completedSession?.endedAt, Date(timeIntervalSince1970: 20))
        XCTAssertEqual(transition.activeSession?.connection, connectionB)
    }

    func testCounterResetEstablishesNewBaselineWithoutNegativeUsage() {
        var engine = UsageAccountingEngine()

        _ = engine.process(sample(at: 0, connection: connectionA, received: 100, sent: 50))
        let reset = engine.process(sample(at: 10, connection: connectionA, received: 3, sent: 2))
        let next = engine.process(sample(at: 20, connection: connectionA, received: 8, sent: 7))

        XCTAssertTrue(reset.resetBaseline)
        XCTAssertEqual(reset.delta, .zero)
        XCTAssertEqual(next.delta, InterfaceCounters(receivedBytes: 5, sentBytes: 5))
        XCTAssertEqual(next.activeSession?.totalBytes, 10)
    }

    func testDisconnectClosesSessionAndReconnectStartsFreshBaseline() {
        var engine = UsageAccountingEngine()

        _ = engine.process(sample(at: 0, connection: connectionA, received: 100, sent: 10))
        _ = engine.process(sample(at: 10, connection: connectionA, received: 125, sent: 12))
        let disconnect = engine.process(NetworkSample(
            date: Date(timeIntervalSince1970: 20),
            connection: nil,
            counters: nil
        ))
        let reconnect = engine.process(sample(at: 30, connection: connectionA, received: 1, sent: 1))

        XCTAssertEqual(disconnect.completedSession?.totalBytes, 27)
        XCTAssertNil(disconnect.activeSession)
        XCTAssertTrue(reconnect.startedNewSession)
        XCTAssertEqual(reconnect.delta, .zero)
    }

    func testRatesUseActualElapsedTimeAcrossIntervalChanges() {
        var engine = UsageAccountingEngine()
        _ = engine.process(sample(at: 0, connection: connectionA, received: 0, sent: 0))
        XCTAssertNil(engine.rate)
        for time in [5.0, 15, 30, 37.5] {
            _ = engine.process(sample(at: time, connection: connectionA, received: UInt64(time * 120), sent: UInt64(time * 20)))
            XCTAssertEqual(engine.rate?.download, 120)
            XCTAssertEqual(engine.rate?.upload, 20)
            XCTAssertEqual(engine.rate?.combined, 140)
        }
        _ = engine.process(sample(at: 42.5, connection: connectionA, received: 4500, sent: 750))
        XCTAssertEqual(engine.rate?.combined, 0)
    }

    func testRateRejectsSleepGapsAndInvalidTimestampsWithoutLosingTraffic() {
        var engine = UsageAccountingEngine()
        _ = engine.process(sample(at: 0, connection: connectionA, received: 100, sent: 0))
        _ = engine.process(sample(at: 5, connection: connectionA, received: 150, sent: 0))
        XCTAssertEqual(engine.rate?.download, 10)
        let delayed = engine.process(sample(at: 600, connection: connectionA, received: 850, sent: 0))
        XCTAssertNil(engine.rate)
        XCTAssertEqual(delayed.delta.receivedBytes, 700)
        _ = engine.process(sample(at: 610, connection: connectionA, received: 870, sent: 0))
        XCTAssertEqual(engine.rate?.download, 2)
        _ = engine.process(sample(at: 610, connection: connectionA, received: 880, sent: 0))
        XCTAssertNil(engine.rate)
        _ = engine.process(sample(at: 609, connection: connectionA, received: 890, sent: 0))
        XCTAssertNil(engine.rate)
    }

    func testRateNeedsFreshSamplesAfterSwitchResetAndWake() {
        var engine = UsageAccountingEngine()
        _ = engine.process(sample(at: 0, connection: connectionA, received: 1, sent: 10))
        _ = engine.process(sample(at: 5, connection: connectionA, received: 101, sent: 10))
        XCTAssertEqual(engine.rate?.combined, 20)
        _ = engine.process(sample(at: 10, connection: connectionB, received: 1000000, sent: 42))
        XCTAssertNil(engine.rate)
        _ = engine.process(sample(at: 15, connection: connectionB, received: 1000025, sent: 42))
        XCTAssertEqual(engine.rate?.combined, 5)
        _ = engine.process(sample(at: 20, connection: connectionB, received: 12, sent: 2))
        XCTAssertNil(engine.rate)
        _ = engine.process(sample(at: 25, connection: connectionB, received: 17, sent: 2))
        XCTAssertEqual(engine.rate?.combined, 1)
        _ = engine.process(NetworkSample(date: Date(timeIntervalSince1970: 26), connection: nil, counters: nil))
        XCTAssertNil(engine.rate)
        _ = engine.process(sample(at: 400, connection: connectionB, received: 2000000, sent: 500))
        XCTAssertNil(engine.rate)
        _ = engine.process(sample(at: 410, connection: connectionB, received: 2000010, sent: 530))
        XCTAssertEqual(engine.rate?.combined, 4)
        _ = engine.process(NetworkSample(date: Date(timeIntervalSince1970: 415), connection: connectionB, counters: nil))
        XCTAssertNil(engine.rate)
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
