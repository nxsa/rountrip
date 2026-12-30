import CoreWLAN
import Foundation
import RoundtripCore

struct WiFiConnectionInfo {
    let networkID: String
    let bssid: String?
    let security: String?
}

enum WiFiConnectionInfoProvider {
    static func info(for connection: NetworkConnection) -> WiFiConnectionInfo? {
        guard let interface = CWWiFiClient.shared().interface(withName: connection.interfaceName),
              let ssid = interface.ssid(), connection.identifier == "wifi:ssid:\(ssid)" else { return nil }

        let info = WiFiConnectionInfo(
            networkID: connection.id,
            bssid: interface.bssid(),
            security: securityName(interface.security())
        )
        guard interface.ssid() == ssid else { return nil }
        return info
    }

    private static func securityName(_ security: CWSecurity) -> String? {
        if security == .none { return "Open" }
        if security == .wpa3Personal { return "WPA3 Personal" }
        if security == .wpa3Enterprise { return "WPA3 Enterprise" }
        if security == .wpa2Personal { return "WPA2 Personal" }
        if security == .wpa2Enterprise { return "WPA2 Enterprise" }
        if security == .wpaPersonal || security == .wpaPersonalMixed {
            return "WPA Personal"
        }
        if security == .wpaEnterpriseMixed {
            return "Enterprise"
        }
        if security == .dynamicWEP {
            return "WEP"
        }
        return nil
    }
}
