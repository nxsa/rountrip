import RoundtripCore

@MainActor
protocol NetworkSampleProviding: AnyObject {
    var onSample: ((NetworkSample) -> Void)? { get set }

    func start()
    func stop()
}
