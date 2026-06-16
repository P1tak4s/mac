import SwiftUI

/// Live system telemetry for the Performance, Activity and Overview pages.
///
/// A fast tick (≈1.5 s) updates CPU/RAM/disk and pushes them into rolling history
/// buffers for the live charts. A slower cadence refreshes the process list and
/// battery (those shell out, so we don't do them every tick).
@MainActor
final class MetricsViewModel: ObservableObject {
    @Published var cpu: Double = 0
    @Published var memory = MemoryInfo.current()
    @Published var disk = DiskInfo.current()
    @Published var battery: BatteryInfo? = nil
    @Published var processes: [ProcessSample] = []
    @Published var systemInfo = MacSystemInfo.current()

    @Published var cpuHistory: [Double] = []
    @Published var memHistory: [Double] = []

    private let cpuMonitor = CPUMonitor()
    private var task: Task<Void, Never>?
    private let historyLength = 48
    private var tick = 0

    func start() {
        guard task == nil else { return }
        _ = cpuMonitor.sample()   // prime the delta baseline
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func refresh() async {
        let cpu = cpuMonitor.sample()
        let mem = MemoryInfo.current()
        self.cpu = cpu
        self.memory = mem
        self.disk = DiskInfo.current()
        push(&cpuHistory, cpu)
        push(&memHistory, mem.usedFraction)

        // Heavier sources every 3rd tick (~4.5 s).
        if tick % 3 == 0 {
            let procs = await Task.detached(priority: .utility) { ProcessLister.snapshot(limit: 80) }.value
            let batt = await Task.detached(priority: .utility) { BatteryInfo.current() }.value
            self.processes = procs
            self.battery = batt
        }
        tick &+= 1
    }

    private func push(_ buffer: inout [Double], _ value: Double) {
        buffer.append(value)
        if buffer.count > historyLength { buffer.removeFirst(buffer.count - historyLength) }
    }

    var topByCPU: [ProcessSample] { Array(processes.sorted { $0.cpu > $1.cpu }.prefix(8)) }
    var topByMemory: [ProcessSample] { Array(processes.sorted { $0.memoryMB > $1.memoryMB }.prefix(8)) }
}
