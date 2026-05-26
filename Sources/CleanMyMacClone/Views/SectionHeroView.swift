import SwiftUI

struct SectionHeroView: View {
    let section: AppSection
    let isScanning: Bool
    let scanProgress: Double
    let currentlyScanning: JunkCategoryKind?
    let onScan: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            HStack(alignment: .center, spacing: 56) {
                HeroIllustration(section: section)

                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.heroTitle)
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(.white)
                        Text(section.subtitle)
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.78))
                            .frame(maxWidth: 460, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !section.features.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(section.features) { feat in
                                HStack(spacing: 14) {
                                    ZStack {
                                        Circle()
                                            .fill(
                                                LinearGradient(
                                                    colors: [section.accent.opacity(0.95),
                                                             section.accent.opacity(0.55)],
                                                    startPoint: .top, endPoint: .bottom
                                                )
                                            )
                                        Image(systemName: feat.symbol)
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                    .frame(width: 32, height: 32)
                                    .shadow(color: section.accent.opacity(0.45), radius: 6, y: 2)

                                    Text(feat.title)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                    } else if section == .myTools {
                        Text("Coming in a future release.")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 56)

            Spacer(minLength: 20)

            VStack(spacing: 10) {
                ScanRoundButton(
                    section: section,
                    isScanning: isScanning,
                    enabled: section.isImplemented && !isScanning,
                    onTap: onScan
                )
                if isScanning, let cur = currentlyScanning {
                    Text("Scanning \(cur.rawValue)…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                } else if !section.isImplemented {
                    Text("Coming soon")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .padding(.bottom, 46)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 30)
    }
}

// MARK: Illustration

struct HeroIllustration: View {
    let section: AppSection
    @State private var float = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 78, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [section.accent.opacity(0.80), section.accent.opacity(0.45)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .frame(width: 270, height: 230)
                .overlay(
                    RoundedRectangle(cornerRadius: 78, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.45), .white.opacity(0.05)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(color: section.accent.opacity(0.55), radius: 38, y: 16)
                .shadow(color: .black.opacity(0.35), radius: 16, y: 6)

            Ellipse()
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.38), .clear],
                        startPoint: .top, endPoint: .center
                    )
                )
                .frame(width: 210, height: 70)
                .offset(y: -68)
                .blur(radius: 6)
                .blendMode(.plusLighter)
                .opacity(0.9)

            Image(systemName: section.heroIcon)
                .font(.system(size: 92, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: section.accent.opacity(0.85), radius: 18, y: 5)
        }
        .frame(width: 320, height: 280)
        .offset(y: float ? -6 : 0)
        .animation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true), value: float)
        .onAppear { float = true }
    }
}

// MARK: Big round Scan button

struct ScanRoundButton: View {
    let section: AppSection
    let isScanning: Bool
    let enabled: Bool
    let onTap: () -> Void
    @State private var pulse = false

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: enabled
                                ? [section.accent, section.accent.opacity(0.55)]
                                : [Color.white.opacity(0.10), Color.white.opacity(0.04)],
                            center: .center,
                            startRadius: 8,
                            endRadius: 92
                        )
                    )
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.55), .white.opacity(0.08)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )

                if isScanning {
                    ProgressView()
                        .controlSize(.large)
                        .tint(.white)
                } else {
                    Text(enabled ? "Scan" : "—")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 140, height: 140)
            .shadow(color: enabled ? section.accent.opacity(0.55) : .clear,
                    radius: pulse ? 38 : 22, y: 4)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onAppear { withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { pulse = true } }
    }
}
