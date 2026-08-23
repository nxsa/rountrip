import RoundtripCore

@MainActor
protocol NetworkSampleProviding: AnyObject {
    var onSample: ((NetworkSample) -> Void)? { get set }
    var locationPermissionDenied: Bool { get }

    func start()
    func stop()
}
