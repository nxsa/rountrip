import CoreWLAN
@preconcurrency import CoreLocation
import Foundation
import Network
import AppKit
import RoundtripCore

@MainActor
final class SystemNetworkSampleProvider: NetworkSampleProviding {
    var onSample: ((NetworkSample) -> Void)?
    var locationPermissionDenied: Bool {
        locationPermission.isDenied
    }

    private let pathMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.roundtrip.network-monitor")
    private let counterReader = InterfaceCounterReader()
    private let samplingInterval: TimeInterval
    private let locationPermission = LocationPermissionRequester()
    private var currentPath: NWPath?
    private var timer: Timer?
    private var workspaceObservers: [NSObjectProtocol] = []

    init() {
        let configuredInterval = UserDefaults.standard.double(forKey: "samplingInterval")
        samplingInterval = configuredInterval > 0 ? configuredInterval : 10
    }

    func start() {
        RoundtripDiagnostics.monitoring.info("Starting network sampling")
        locationPermission.start { [weak self] in
            self?.emitSample()
        }
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor [weak self] in
                self?.currentPath = path
                self?.emitSample()
            }
        }
        pathMonitor.start(queue: monitorQueue)

        timer = Timer.scheduledTimer(withTimeInterval: samplingInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.emitSample()
            }
        }

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers = [
            workspaceCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.emitDisconnectedSample()
                }
            },
            workspaceCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.currentPath = nil
                }
            }
        ]
    }

    func stop() {
        RoundtripDiagnostics.monitoring.info("Stopping network sampling")
        timer?.invalidate()
        timer = nil
        pathMonitor.cancel()

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach { workspaceCenter.removeObserver($0) }
        workspaceObservers.removeAll()
        locationPermission.stop()
    }

    private func emitDisconnectedSample() {
        currentPath = nil
        onSample?(NetworkSample(date: Date(), connection: nil, counters: nil))
    }

    private func emitSample() {
        guard let currentPath else {
            onSample?(NetworkSample(date: Date(), connection: nil, counters: nil))
            return
        }
        let connection = makeConnection(from: currentPath)
        let counters = connection.flatMap { counterReader.read(interfaceName: $0.interfaceName) }
        onSample?(NetworkSample(date: Date(), connection: connection, counters: counters))
    }

    private func makeConnection(from path: NWPath) -> RoundtripCore.NetworkConnection? {
        guard path.status == .satisfied,
              let interface = path.availableInterfaces.first(where: {
                  $0.type != NWInterface.InterfaceType.loopback
              }) else {
            return nil
        }

        let displayName: String
        let networkIdentifier: String
        let networkNameAvailable: Bool
        switch interface.type {
        case .wifi:
            let ssid = CWWiFiClient.shared().interface(withName: interface.name)?.ssid()
            displayName = ssid ?? "Wi-Fi (SSID unavailable)"
            networkIdentifier = ssid.map { "wifi:ssid:\($0)" } ?? "wifi:interface:\(interface.name)"
            networkNameAvailable = ssid != nil
        case .wiredEthernet:
            displayName = "Ethernet"
            networkIdentifier = "ethernet:\(interface.name)"
            networkNameAvailable = true
        case .cellular:
            displayName = "Mobile Data"
            networkIdentifier = "cellular:\(interface.name)"
            networkNameAvailable = true
        default:
            displayName = interface.name
            networkIdentifier = "interface:\(interface.name)"
            networkNameAvailable = true
        }

        return RoundtripCore.NetworkConnection(
            identifier: networkIdentifier,
            displayName: displayName,
            interfaceName: interface.name,
            networkNameAvailable: networkNameAvailable
        )
    }
}

@MainActor
private final class LocationPermissionRequester: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var onAuthorizationChange: (() -> Void)?

    override init() {
        super.init()
        manager.delegate = self
    }

    var isDenied: Bool {
        manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
    }

    func start(onAuthorizationChange: @escaping () -> Void) {
        self.onAuthorizationChange = onAuthorizationChange
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            onAuthorizationChange()
        }
    }

    func stop() {
        onAuthorizationChange = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onAuthorizationChange?()
    }
}
