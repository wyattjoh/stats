import Darwin

/// Reads the 64-bit byte counters of one interface through the interface MIB sysctl
/// (`net.link.generic.ifdata`, the source `netstat -ib` uses).
///
/// Not `NET_RT_IFLIST2` or `getifaddrs`: both truncate byte counters to 32 bits on macOS 27.
enum NetworkReader {
    static func read(interface: String) -> NetworkCounters? {
        let index = if_nametoindex(interface)
        guard index != 0 else { return nil }

        var mib: [Int32] = [
            CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, Int32(index), IFDATA_GENERAL,
        ]
        var data = ifmibdata()
        var size = MemoryLayout<ifmibdata>.size
        guard sysctl(&mib, UInt32(mib.count), &data, &size, nil, 0) == 0,
            size == MemoryLayout<ifmibdata>.size
        else { return nil }
        return NetworkCounters(
            interface: interface, received: data.ifmd_data.ifi_ibytes,
            sent: data.ifmd_data.ifi_obytes)
    }
}
