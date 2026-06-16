import Foundation
import Darwin
import IOKit.ps

// MARK: - Disk

struct DiskInfo {
    var total: Int64 = 0
    var free: Int64 = 0
    var used: Int64 { max(total - free, 0) }
    var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
    var totalDisplay: String { ByteCountFormatter.string(fromByteCount: total, countStyle: .file) }
    var freeDisplay:  String { ByteCountFormatter.string(fromByteCount: free,  countStyle: .file) }
    var usedDisplay:  String { ByteCountFormatter.string(fromByteCount: used,  countStyle: .file) }
    var percentString: String { "\(Int(usedFraction * 100))%" }
    var summary: String { "\(usedDisplay) of \(totalDisplay) used" }

    static func current() -> DiskInfo {
        let url = URL(fileURLWithPath: "/")
        let values = try? url.resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeTotalCapacityKey
        ])
        let free = Int64(values?.volumeAvailableCapacityForImportantUsage ?? 0)
        let total = Int64(values?.volumeTotalCapacity ?? 0)
        return DiskInfo(total: total, free: free)
    }
}

// MARK: - Memory

struct MemoryInfo {
    var total: UInt64 = 0
    var free: UInt64 = 0
    var used: UInt64 { total > free ? total - free : 0 }
    var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
    var totalDisplay: String { ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .memory) }
    var freeDisplay:  String { ByteCountFormatter.string(fromByteCount: Int64(free),  countStyle: .memory) }
    var usedDisplay:  String { ByteCountFormatter.string(fromByteCount: Int64(used),  countStyle: .memory) }
    var percentString: String { "\(Int(usedFraction * 100))%" }

    static func current() -> MemoryInfo {
        var total: UInt64 = 0
        var len = MemoryLayout<UInt64>.size
        sysctlbyname("hw.memsize", &total, &len, nil, 0)

        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &stats) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reb in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, reb, &count)
            }
        }
        guard result == KERN_SUCCESS else { return MemoryInfo(total: total, free: 0) }
        let pageSize = UInt64(vm_kernel_page_size)
        let freeBytes = (UInt64(stats.free_count)
                       + UInt64(stats.inactive_count)
                       + UInt64(stats.purgeable_count)) * pageSize
        return MemoryInfo(total: total, free: freeBytes)
    }
}

// MARK: - CPU (stateful sampler — needs deltas between calls)

/// Tracks cumulative CPU ticks so each `sample()` returns the busy fraction since
/// the previous call. Create one and poll it on a timer.
final class CPUMonitor {
    private var previous: host_cpu_load_info?

    func sample() -> Double {
        guard let load = Self.hostLoad() else { return 0 }
        defer { previous = load }
        guard let prev = previous else { return 0 }

        // Convert to Double BEFORE subtracting — cpu_ticks are UInt32 and a
        // counter reset/wrap would trap on unsigned underflow.
        let user = Double(load.cpu_ticks.0) - Double(prev.cpu_ticks.0)
        let system = Double(load.cpu_ticks.1) - Double(prev.cpu_ticks.1)
        let idle = Double(load.cpu_ticks.2) - Double(prev.cpu_ticks.2)
        let nice = Double(load.cpu_ticks.3) - Double(prev.cpu_ticks.3)
        let busy = user + system + nice
        let total = busy + idle
        guard busy >= 0, total > 0 else { return 0 }
        return max(0, min(1, busy / total))
    }

    private static func hostLoad() -> host_cpu_load_info? {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info()
        let kr = withUnsafeMutablePointer(to: &info) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reb in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, reb, &count)
            }
        }
        return kr == KERN_SUCCESS ? info : nil
    }
}

// MARK: - Battery

struct BatteryInfo {
    var charge: Int          // 0-100
    var isCharging: Bool
    var cycleCount: Int?
    var healthPercent: Int?  // maxCapacity / designCapacity
    var conditionLabel: String

    /// Returns nil on machines with no battery (desktops).
    static func current() -> BatteryInfo? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              let first = sources.first,
              let desc = IOPSGetPowerSourceDescription(snapshot, first)?.takeUnretainedValue() as? [String: Any]
        else { return nil }

        let cur = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
        let max = desc[kIOPSMaxCapacityKey as String] as? Int ?? 100
        let charge = max > 0 ? Int(Double(cur) / Double(max) * 100) : cur
        let isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false

        let (cycles, health) = batteryHealthFromIORegistry()
        let condition: String
        if let h = health { condition = h >= 80 ? "Normal" : "Service Recommended" }
        else { condition = "Normal" }

        return BatteryInfo(charge: charge, isCharging: isCharging,
                           cycleCount: cycles, healthPercent: health, conditionLabel: condition)
    }

    /// Parse cycle count + health from `ioreg AppleSmartBattery` (no admin needed).
    private static func batteryHealthFromIORegistry() -> (cycles: Int?, health: Int?) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/ioreg")
        proc.arguments = ["-r", "-c", "AppleSmartBattery"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return (nil, nil) }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""

        func intValue(_ key: String) -> Int? {
            guard let range = text.range(of: "\"\(key)\" = ") else { return nil }
            let tail = text[range.upperBound...].prefix(20)
            let digits = tail.prefix { $0.isNumber }
            return Int(digits)
        }
        let cycles = intValue("CycleCount")
        let design = intValue("DesignCapacity")
        var health: Int?
        if let rawMax = intValue("AppleRawMaxCapacity"), let d = design, d > 0 {
            // Both in mAh — the reliable ratio.
            health = min(100, Int(Double(rawMax) / Double(d) * 100))
        } else if let mc = intValue("MaxCapacity") {
            // Apple Silicon reports MaxCapacity already as a percentage (<=100);
            // older Intel reports it in mAh and needs the DesignCapacity ratio.
            if mc <= 100 { health = mc }
            else if let d = design, d > 0 { health = min(100, Int(Double(mc) / Double(d) * 100)) }
        }
        return (cycles, health)
    }
}

// MARK: - Processes

struct ProcessSample: Identifiable, Hashable {
    let id = UUID()
    let pid: Int
    let name: String
    let cpu: Double      // percent
    let memoryMB: Double
}

enum ProcessLister {
    /// Top processes via `ps`, sorted by CPU. `comm` carries the executable path,
    /// so we show the last path component as the friendly name.
    static func snapshot(limit: Int = 60) -> [ProcessSample] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/ps")
        proc.arguments = ["-Aro", "pid=,pcpu=,rss=,comm="]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""

        var out: [ProcessSample] = []
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count >= 4,
                  let pid = Int(parts[0]),
                  let cpu = Double(parts[1]),
                  let rssKB = Double(parts[2]) else { continue }
            let comm = parts[3...].joined(separator: " ")
            let name = (comm as NSString).lastPathComponent
            if name.isEmpty { continue }
            out.append(ProcessSample(pid: pid, name: name, cpu: cpu, memoryMB: rssKB / 1024))
            if out.count >= limit { break }
        }
        return out
    }
}

// MARK: - Static system info

struct MacSystemInfo {
    var model: String
    var chip: String
    var cores: Int
    var osVersion: String

    static func current() -> MacSystemInfo {
        MacSystemInfo(
            model: sysctlString("hw.model") ?? "Mac",
            chip: sysctlString("machdep.cpu.brand_string") ?? sysctlString("hw.model") ?? "Apple Silicon",
            cores: ProcessInfo.processInfo.processorCount,
            osVersion: ProcessInfo.processInfo.operatingSystemVersionString
                .replacingOccurrences(of: "Version ", with: "")
        )
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let s = String(cString: buffer)
        return s.isEmpty ? nil : s
    }
}
