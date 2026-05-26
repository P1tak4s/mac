import SwiftUI
import Darwin

struct ActivityView: View {
    let section: AppSection
    @State private var disk = DiskInfo()
    @State private var memory = MemoryInfo()
    @State private var hostname: String = Host.current().localizedName ?? "Mac"
    @State private var refreshTask: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                LazyVGrid(columns: [
                    GridItem(.flexible(), spacing: 16),
                    GridItem(.flexible(), spacing: 16)
                ], spacing: 16) {
                    DiskHealthCard(disk: disk, hostname: hostname)
                    MemoryCard(memory: memory)
                }
                SystemFactsCard(disk: disk, memory: memory)
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 28)
            .padding(.top, 32)
        }
        .task {
            refresh()
            refreshTask = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 3 * 1_000_000_000)
                    await MainActor.run { refresh() }
                }
            }
        }
        .onDisappear { refreshTask?.cancel() }
    }

    private func refresh() {
        disk = DiskInfo.current()
        memory = MemoryInfo.current()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(section.heroTitle)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
            Text("Live system health for \(hostname).")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.7))
        }
    }
}

// MARK: Disk

private struct DiskHealthCard: View {
    let disk: DiskInfo
    let hostname: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Mac Health")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))
                .textCase(.uppercase)
                .tracking(1.2)

            HStack(spacing: 22) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: disk.usedFraction)
                        .stroke(
                            AngularGradient(
                                colors: [.green, .yellow, .orange, .red],
                                center: .center,
                                startAngle: .degrees(-90),
                                endAngle: .degrees(270)
                            ),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.6), value: disk.usedFraction)
                    VStack(spacing: 2) {
                        Text(disk.percentString)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("used")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                .frame(width: 112, height: 112)

                VStack(alignment: .leading, spacing: 6) {
                    Text(healthLabel)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(healthColor)
                    Text(disk.summary)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.7))
                    Text(hostname)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .background(cardBg)
    }

    private var healthLabel: String {
        switch disk.usedFraction {
        case ..<0.7:  return "Good"
        case ..<0.85: return "Okay"
        case ..<0.95: return "Tight"
        default:      return "Low Space"
        }
    }
    private var healthColor: Color {
        switch disk.usedFraction {
        case ..<0.7:  return .green
        case ..<0.85: return .yellow
        case ..<0.95: return .orange
        default:      return .red
        }
    }
}

private struct MemoryCard: View {
    let memory: MemoryInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Memory")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))
                .textCase(.uppercase)
                .tracking(1.2)

            HStack(spacing: 22) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: memory.usedFraction)
                        .stroke(
                            LinearGradient(
                                colors: [Color(red: 0.45, green: 0.72, blue: 1.00),
                                         Color(red: 0.62, green: 0.45, blue: 0.95)],
                                startPoint: .top, endPoint: .bottom
                            ),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.6), value: memory.usedFraction)
                    VStack(spacing: 2) {
                        Text(memory.percentString)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("used")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                .frame(width: 112, height: 112)

                VStack(alignment: .leading, spacing: 6) {
                    Text(memory.usedDisplay)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                    Text("of \(memory.totalDisplay)")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.65))
                    Text("\(memory.freeDisplay) free")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .background(cardBg)
    }
}

private struct SystemFactsCard: View {
    let disk: DiskInfo
    let memory: MemoryInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Facts")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))
                .textCase(.uppercase)
                .tracking(1.2)

            HStack(spacing: 22) {
                Fact(label: "Total Storage", value: disk.totalDisplay, symbol: "internaldrive.fill", tint: .blue)
                Fact(label: "Free Storage", value: disk.freeDisplay, symbol: "tray.full.fill", tint: .green)
                Fact(label: "Total Memory", value: memory.totalDisplay, symbol: "memorychip.fill", tint: .purple)
                Fact(label: "macOS Version", value: ProcessInfo.processInfo.operatingSystemVersionString
                    .replacingOccurrences(of: "Version ", with: ""), symbol: "applelogo", tint: .gray)
            }
        }
        .padding(20)
        .background(cardBg)
    }
}

private struct Fact: View {
    let label: String, value: String, symbol: String, tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tint.opacity(0.25))
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint)
            }
            .frame(width: 30, height: 30)
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private var cardBg: some View {
    ZStack {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color.white.opacity(0.07))
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(Color.white.opacity(0.12), lineWidth: 1)
    }
}

// MARK: System info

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
        // total physical RAM
        var total: UInt64 = 0
        var len = MemoryLayout<UInt64>.size
        sysctlbyname("hw.memsize", &total, &len, nil, 0)

        // VM statistics — "free" approximated as free + inactive + purgeable
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &stats) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reb in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, reb, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return MemoryInfo(total: total, free: 0)
        }
        let pageSize = UInt64(vm_kernel_page_size)
        let freeBytes = (UInt64(stats.free_count)
                       + UInt64(stats.inactive_count)
                       + UInt64(stats.purgeable_count)) * pageSize
        return MemoryInfo(total: total, free: freeBytes)
    }
}
