import Foundation

public struct NetworkConnection: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let identifier: String
    public let displayName: String
    public let interfaceName: String
    public let networkNameAvailable: Bool

    public init(
        identifier: String,
        displayName: String,
        interfaceName: String,
        networkNameAvailable: Bool = true
    ) {
        self.identifier = identifier
        self.displayName = displayName
        self.interfaceName = interfaceName
        self.networkNameAvailable = networkNameAvailable
    }

    public var id: String {
        identifier
    }
}

public struct InterfaceCounters: Codable, Equatable, Sendable {
    public let receivedBytes: UInt64
    public let sentBytes: UInt64

    public init(receivedBytes: UInt64, sentBytes: UInt64) {
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
    }

    public static let zero = InterfaceCounters(receivedBytes: 0, sentBytes: 0)
}

public struct NetworkSample: Equatable, Sendable {
    public let date: Date
    public let connection: NetworkConnection?
    public let counters: InterfaceCounters?

    public init(date: Date, connection: NetworkConnection?, counters: InterfaceCounters?) {
        self.date = date
        self.connection = connection
        self.counters = counters
    }
}

public struct UsageSession: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let connection: NetworkConnection
    public let startedAt: Date
    public private(set) var endedAt: Date?
    public private(set) var downloadedBytes: UInt64
    public private(set) var uploadedBytes: UInt64

    public init(
        id: UUID = UUID(),
        connection: NetworkConnection,
        startedAt: Date,
        endedAt: Date? = nil,
        downloadedBytes: UInt64 = 0,
        uploadedBytes: UInt64 = 0
    ) {
        self.id = id
        self.connection = connection
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.downloadedBytes = downloadedBytes
        self.uploadedBytes = uploadedBytes
    }

    public var totalBytes: UInt64 {
        downloadedBytes &+ uploadedBytes
    }

    public mutating func add(downloaded: UInt64, uploaded: UInt64) {
        downloadedBytes &+= downloaded
        uploadedBytes &+= uploaded
    }

    public mutating func end(at date: Date) {
        endedAt = date
    }
}

public struct UsageBucket: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let networkIdentifier: String
    public let startedAt: Date
    public private(set) var downloadedBytes: UInt64
    public private(set) var uploadedBytes: UInt64

    public init(
        id: UUID = UUID(),
        networkIdentifier: String,
        startedAt: Date,
        downloadedBytes: UInt64 = 0,
        uploadedBytes: UInt64 = 0
    ) {
        self.id = id
        self.networkIdentifier = networkIdentifier
        self.startedAt = startedAt
        self.downloadedBytes = downloadedBytes
        self.uploadedBytes = uploadedBytes
    }

    public var totalBytes: UInt64 {
        downloadedBytes &+ uploadedBytes
    }

    public mutating func add(_ delta: InterfaceCounters) {
        downloadedBytes &+= delta.receivedBytes
        uploadedBytes &+= delta.sentBytes
    }
}

public struct UsageSummary: Codable, Equatable, Sendable {
    public private(set) var downloadedBytes: UInt64
    public private(set) var uploadedBytes: UInt64

    public init(downloadedBytes: UInt64 = 0, uploadedBytes: UInt64 = 0) {
        self.downloadedBytes = downloadedBytes
        self.uploadedBytes = uploadedBytes
    }

    public var totalBytes: UInt64 {
        downloadedBytes &+ uploadedBytes
    }

    public mutating func add(_ delta: InterfaceCounters) {
        downloadedBytes &+= delta.receivedBytes
        uploadedBytes &+= delta.sentBytes
    }
}

public struct NetworkUsage: Equatable, Identifiable, Sendable {
    public let connection: NetworkConnection
    public let summary: UsageSummary

    public init(connection: NetworkConnection, summary: UsageSummary) {
        self.connection = connection
        self.summary = summary
    }

    public var id: String {
        connection.identifier
    }
}

public struct UsageChartPoint: Equatable, Identifiable, Sendable {
    public let date: Date
    public let summary: UsageSummary

    /// A missing bucket carries no evidence of measured zero traffic.
    public let hasMeasurement: Bool

    public init(date: Date, summary: UsageSummary, hasMeasurement: Bool = true) {
        self.hasMeasurement = hasMeasurement
        self.date = date
        self.summary = summary
    }

    public var id: Date {
        date
    }
}

public struct AccountingEvent: Equatable, Sendable {
    public let delta: InterfaceCounters
    public let completedSession: UsageSession?
    public let activeSession: UsageSession?
    public let startedNewSession: Bool
    public let resetBaseline: Bool

    public init(
        delta: InterfaceCounters = .zero,
        completedSession: UsageSession? = nil,
        activeSession: UsageSession? = nil,
        startedNewSession: Bool = false,
        resetBaseline: Bool = false
    ) {
        self.delta = delta
        self.completedSession = completedSession
        self.activeSession = activeSession
        self.startedNewSession = startedNewSession
        self.resetBaseline = resetBaseline
    }
}
