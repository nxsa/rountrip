import Darwin
import RoundtripCore

struct InterfaceCounterReader {
    func isLinkUp(interfaceName: String) -> Bool {
        var addresses: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addresses) == 0, let addresses else { return false }
        defer { freeifaddrs(addresses) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = addresses
        while let entry = cursor {
            let interface = entry.pointee
            if let namePointer = interface.ifa_name,
               String(cString: namePointer) == interfaceName,
               interface.ifa_flags & UInt32(IFF_UP) != 0,
               interface.ifa_flags & UInt32(IFF_RUNNING) != 0 {
                return true
            }
            cursor = interface.ifa_next
        }
        return false
    }

    func read(interfaceName: String) -> InterfaceCounters? {
        var addresses: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addresses) == 0, let addresses else { return nil }
        defer { freeifaddrs(addresses) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = addresses
        while let entry = cursor {
            let interface = entry.pointee
            guard let namePointer = interface.ifa_name,
                  String(cString: namePointer) == interfaceName,
                  let address = interface.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_LINK),
                  let data = interface.ifa_data else {
                cursor = interface.ifa_next
                continue
            }

            let statistics = data.assumingMemoryBound(to: if_data.self).pointee
            return InterfaceCounters(
                receivedBytes: UInt64(statistics.ifi_ibytes),
                sentBytes: UInt64(statistics.ifi_obytes)
            )
        }

        return nil
    }
}
