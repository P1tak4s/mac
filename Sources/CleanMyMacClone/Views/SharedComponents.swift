import SwiftUI

/// "Safe to clean" / "Review first" pill used on category cards and the dashboard.
struct SafetyPill: View {
    let level: SafetyLevel
    var compact: Bool = false

    private var color: Color {
        level == .safe ? Color(red: 0.36, green: 0.86, blue: 0.52)
                       : Color(red: 1.0, green: 0.72, blue: 0.28)
    }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: level.symbol)
                .font(.system(size: compact ? 9 : 10, weight: .bold))
            if !compact {
                Text(level.label)
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.3)
            }
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 7 : 9)
        .padding(.vertical, compact ? 3 : 4)
        .background(color.opacity(0.16), in: Capsule())
        .overlay(Capsule().stroke(color.opacity(0.35), lineWidth: 0.8))
    }
}

/// Standard frosted-glass card chrome used across the app.
struct GlassCardBackground: View {
    var cornerRadius: CGFloat = 18
    var tint: Color = .clear

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.white.opacity(0.07))
            if tint != .clear {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(LinearGradient(colors: [tint.opacity(0.16), .clear],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(LinearGradient(colors: [.white.opacity(0.20), .white.opacity(0.05)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 16, y: 6)
    }
}

/// A pill button used for secondary actions (Rescan, Review, Open Settings…).
struct PillButton: View {
    let title: String
    var systemImage: String? = nil
    var filled: Bool = false
    var tint: Color = .white
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.system(size: 12, weight: filled ? .bold : .medium))
            .padding(.horizontal, 15).padding(.vertical, 8)
            .background(filled ? AnyShapeStyle(tint) : AnyShapeStyle(Color.white.opacity(hover ? 0.20 : 0.14)))
            .foregroundStyle(filled ? .black : .white)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
