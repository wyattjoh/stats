import Darwin

/// Reads the 64-bit byte counters of one interface through the interface MIB sysctl
/// (`net.link.generic.ifdata`, the source `netstat -ib` uses).
///
/// The spec asked for `NET_RT_IFLIST2` / `if_msghdr2`, but on macOS 27 its `ifi_ibytes` is
/// truncated to 32 bits (verified: it wraps at 4 GiB while `netstat -ib` keeps counting), so it
/// is not used. Nor is `getifaddrs`, whose link data is 32-bit.
/// No arithmetic beyond unpacking.
enum NetworkReader {
    static func read(interface: String) -> NetworkCounters? {
        let index = if_nametoindex(interface)
        guard index != 0 else { return nil }

        var mib: [Int32] = [
            CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, Int32(index), IFDATA_GENERAL,
        ]
        var data = ifmibdata()
        var size = MemoryLayout<ifmibdata>.size
        guard sysctl(&mib, UInt32(mib.count), &data, &size, nil, 0) == 0 else { return nil }
        return NetworkCounters(
            interface: interface, received: data.ifmd_data.ifi_ibytes,
            sent: data.ifmd_data.ifi_obytes)
    }
}
