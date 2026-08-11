import OSLog

enum RoundtripDiagnostics {
    static let app = Logger(subsystem: "com.cadmus.roundtrip", category: "App")
    static let monitoring = Logger(subsystem: "com.cadmus.roundtrip", category: "Monitoring")
    static let persistence = Logger(subsystem: "com.cadmus.roundtrip", category: "Persistence")
    static let ui = Logger(subsystem: "com.cadmus.roundtrip", category: "UI")
}
