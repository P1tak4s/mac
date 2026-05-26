import SwiftUI

struct HeaderView: View {
    @ObservedObject var vm: ScannerViewModel

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Smart Scan")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                statusLine
            }

            Spacer()

            Button {
                Task { vm.reset(); await vm.startScan() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise")
                    Text("Start Over")
                }
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(.white.opacity(0.14))
                .foregroundStyle(.white)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(vm.isScanning)
            .opacity(vm.isScanning ? 0.5 : 1)

            Button {
                // Placeholder for purchase flow
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "lock.open.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("Unlock Full Version")
                }
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 18).padding(.vertical, 9)
                .background(
                    LinearGradient(
                        colors: [Color(red: 1, green: 0.88, blue: 0.25), Color(red: 1, green: 0.72, blue: 0.10)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .foregroundStyle(.black)
                .clipShape(Capsule())
                .shadow(color: .yellow.opacity(0.3), radius: 10, y: 2)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 22)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.25), Color.black.opacity(0.05)],
                startPoint: .top, endPoint: .bottom
            )
        )
    }

    @ViewBuilder
    private var statusLine: some View {
        if vm.isScanning, let current = vm.currentlyScanning {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).tint(.white)
                Text("Scanning \(current.rawValue)…")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
            }
        } else if vm.totalToFree > 0 {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                Text("\(vm.displayTotalToFree) of junk can be cleaned")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.75))
            }
        } else {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.yellow)
                Text("Your Mac looks clean.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }
}
