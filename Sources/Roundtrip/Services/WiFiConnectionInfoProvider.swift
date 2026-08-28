import CoreWLAN
import Foundation

struct WiFiConnectionInfo {
    let bssid: String?
    let security: String?
}

enum WiFiConnectionInfoProvider {
    static func info(for interfaceName: String) -> WiFiConnectionInfo {
        guard let interface = CWWiFiClient.shared().interface(withName: interfaceName) else {
            return WiFiConnectionInfo(bssid: nil, security: nil)
        }

        return WiFiConnectionInfo(
            bssid: interface.bssid(),
            security: securityName(interface.security())
        )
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
