import Foundation
import RoundtripCore

@MainActor
protocol NetworkSampleProviding: AnyObject {
    var onSample: ((NetworkSample) -> Void)? { get set }
    var locationPermissionDenied: Bool { get }

    func start()
    func stop()
    func updateSamplingInterval(_ interval: TimeInterval)
}

extension NetworkSampleProviding {
    func updateSamplingInterval(_ interval: TimeInterval) {}
}
