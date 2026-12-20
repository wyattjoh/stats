import Darwin

/// The host port for Mach readers. Taken once: every `mach_host_self()` call adds a port reference
/// that would otherwise leak per sample.
enum MachHost {
    static let port = mach_host_self()
}
