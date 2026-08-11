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
