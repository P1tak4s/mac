import SwiftUI

// MARK: - Palette (locked Mac CleanUP tokens)

enum Palette {
    // Base & surfaces
    static let bgBase       = Color(red: 0.039, green: 0.047, blue: 0.071)
    static let bgSunken     = Color(red: 0.027, green: 0.031, blue: 0.051)
    static let surface      = Color(red: 0.071, green: 0.082, blue: 0.122)
    static let surfaceHi    = Color(red: 0.102, green: 0.118, blue: 0.165)
    static let glassFill    = Color(white: 1, opacity: 0.045)
    static let glassFillHi  = Color(white: 1, opacity: 0.075)
    static let hairline     = Color(white: 1, opacity: 0.10)
    static let hairlineDim  = Color(white: 1, opacity: 0.03)
    static let borderStrong = Color(red: 0.180, green: 0.204, blue: 0.278)

    // Text
    static let textPrimary   = Color(red: 0.957, green: 0.965, blue: 0.984)
    static let textSecondary = Color(red: 0.643, green: 0.678, blue: 0.761)
    static let textTertiary  = Color(red: 0.369, green: 0.400, blue: 0.475)

    // Accents
    static let teal       = Color(red: 0.176, green: 0.831, blue: 0.749)
    static let tealDeep   = Color(red: 0.078, green: 0.722, blue: 0.651)
    static let purple     = Color(red: 0.545, green: 0.498, blue: 0.961)
    static let purpleDeep = Color(red: 0.427, green: 0.369, blue: 0.941)

    // Semantic
    static let success = Color(red: 0.204, green: 0.827, blue: 0.600)
    static let warning = Color(red: 0.961, green: 0.710, blue: 0.267)
    static let danger  = Color(red: 0.949, green: 0.329, blue: 0.357)

    // Shadow (navy-tinted, never pure black)
    static let shadow = Color(red: 0.020, green: 0.027, blue: 0.047)

    /// The single controlled category ramp (donut + treemap). Never a rainbow.
    static let cat: [Color] = [
        Color(red: 0.176, green: 0.831, blue: 0.749), // teal       Apps
        Color(red: 0.235, green: 0.682, blue: 0.776), // teal-cyan  Documents
        Color(red: 0.357, green: 0.553, blue: 0.886), // periwinkle Photos
        Color(red: 0.545, green: 0.498, blue: 0.961), // purple     Media
        Color(red: 0.420, green: 0.451, blue: 0.616), // slate-1    System
        Color(red: 0.290, green: 0.318, blue: 0.435)  // slate-2    Other/Caches
    ]

    static func category(_ index: Int) -> Color { cat[index % cat.count] }
}

// MARK: - Per-section accent (drives the colorful theme through the environment)

private struct RouteAccentKey: EnvironmentKey { static let defaultValue: Color = Palette.teal }
extension EnvironmentValues {
    var routeAccent: Color {
        get { self[RouteAccentKey.self] }
        set { self[RouteAccentKey.self] = newValue }
    }
}

// MARK: - Gradients

enum Gradients {
    static let accentTeal = LinearGradient(colors: [Palette.teal, Palette.tealDeep],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
    static let accentPurple = LinearGradient(colors: [Palette.purple, Palette.purpleDeep],
                                             startPoint: .topLeading, endPoint: .bottomTrailing)
    static let dataSweep = AngularGradient(
        colors: [Palette.teal, Color(red: 0.357, green: 0.553, blue: 0.886), Palette.purple, Palette.teal],
        center: .center, startAngle: .degrees(-90), endAngle: .degrees(270))
}

/// The one window field — a graphite-navy aura with two faint blooms. Root only.
struct AuraBackground: View {
    var body: some View {
        ZStack {
            Palette.bgBase
            RadialGradient(colors: [Palette.teal.opacity(0.10), .clear],
                           center: UnitPoint(x: 0.18, y: 0.0), startRadius: 0, endRadius: 640)
            RadialGradient(colors: [Palette.purple.opacity(0.09), .clear],
                           center: UnitPoint(x: 1.0, y: 1.0), startRadius: 0, endRadius: 760)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Typography

extension Font {
    static let auraDisplay    = Font.system(size: 34, weight: .bold,     design: .rounded)
    static let auraLargeTitle = Font.system(size: 28, weight: .semibold)
    static let auraTitle      = Font.system(size: 20, weight: .semibold)
    static let auraHeadline   = Font.system(size: 15, weight: .semibold)
    static let auraBody       = Font.system(size: 13, weight: .regular)
    static let auraBodyEmph   = Font.system(size: 13, weight: .medium)
    static let auraCallout    = Font.system(size: 12, weight: .medium)
    static let auraCaption    = Font.system(size: 11, weight: .regular)
    static let auraEyebrow    = Font.system(size: 10, weight: .semibold)
    static let auraStat       = Font.system(size: 22, weight: .semibold, design: .rounded)
    static let auraStatUnit   = Font.system(size: 13, weight: .medium,   design: .rounded)
    static let auraMono       = Font.system(size: 12, weight: .regular,  design: .monospaced)
    static let auraMonoSm     = Font.system(size: 11, weight: .regular,  design: .monospaced)
}

// MARK: - Spacing / Radius / Elevation

enum Space {
    static let xxs: CGFloat = 2
    static let xs:  CGFloat = 6
    static let sm:  CGFloat = 10
    static let md:  CGFloat = 16
    static let lg:  CGFloat = 24
    static let xl:  CGFloat = 32
    static let xxl: CGFloat = 48
}
enum Radius {
    static let chip:   CGFloat = 8
    static let button: CGFloat = 10
    static let card:   CGFloat = 18
    static let hero:   CGFloat = 24
    static let pill:   CGFloat = 999
}
enum Layout {
    static let sidebarWidth: CGFloat = 244
    static let topBarHeight: CGFloat = 56
    static let rowHeight: CGFloat = 44
    static let sidebarItemHeight: CGFloat = 36
}

// MARK: - Eyebrow label

struct Eyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.auraEyebrow).tracking(0.6)
            .foregroundStyle(Palette.textTertiary)
    }
}

// MARK: - Glass card recipe (canonical — never hand-roll elsewhere)

struct GlassBackground: View {
    var cornerRadius: CGFloat = Radius.card
    var active: Bool = false
    var hover: Bool = false
    @Environment(\.routeAccent) private var accent

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            shape.fill(Palette.surface)
            shape.fill(hover ? Palette.glassFillHi : Palette.glassFill)
            // Faint per-section accent wash — the colorful theme bleeds through the glass.
            shape.fill(LinearGradient(colors: [accent.opacity(hover ? 0.20 : 0.13), accent.opacity(0.02)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            // Glossy top sheen, lit from above.
            shape
                .fill(LinearGradient(colors: [Color.white.opacity(0.12), .clear], startPoint: .top, endPoint: .bottom))
                .blendMode(.plusLighter)
                .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
        }
        .overlay(
            shape.strokeBorder(
                LinearGradient(colors: [hover ? Color.white.opacity(0.28) : Palette.hairline, Palette.hairlineDim],
                               startPoint: .top, endPoint: .bottom),
                lineWidth: 1)
        )
        .overlay(
            shape.strokeBorder(accent.opacity(active ? 0.55 : 0), lineWidth: 1)
        )
    }
}

extension View {
    /// Static glass panel (no hover handling). Caller supplies its own padding.
    func glassCard(cornerRadius: CGFloat = Radius.card, active: Bool = false,
                   shadowRadius: CGFloat = 18, shadowY: CGFloat = 8, shadowOpacity: Double = 0.35) -> some View {
        self
            .background(GlassBackground(cornerRadius: cornerRadius, active: active))
            .shadow(color: Palette.shadow.opacity(shadowOpacity), radius: shadowRadius, y: shadowY)
    }
}

/// Interactive glass card that lifts + brightens on hover (scan cards, tool cards).
struct HoverCard<Content: View>: View {
    var cornerRadius: CGFloat = Radius.card
    var padding: CGFloat = Space.md
    @ViewBuilder var content: () -> Content
    @State private var hover = false

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GlassBackground(cornerRadius: cornerRadius, hover: hover))
            .shadow(color: Palette.shadow.opacity(hover ? 0.45 : 0.35), radius: hover ? 28 : 18, y: hover ? 14 : 8)
            .offset(y: hover ? -1 : 0)
            .animation(.easeOut(duration: 0.12), value: hover)
            .onHover { hover = $0 }
    }
}

// MARK: - Badges

struct StatusBadge: View {
    let text: String
    let tint: Color
    var glyph: String? = nil
    var pulsing: Bool = false
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 5) {
            if let glyph {
                Image(systemName: glyph).font(.system(size: 9, weight: .bold))
            } else {
                Circle().fill(tint).frame(width: 6, height: 6).opacity(pulsing && pulse ? 0.4 : 1)
            }
            Text(text).font(.auraCallout).fontWeight(.semibold)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, Space.xs).padding(.vertical, 3)
        .background(tint.opacity(0.15), in: Capsule())
        .onAppear {
            if pulsing { withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true } }
        }
    }
}

/// Maps the engine's SafetyLevel to the locked safety badge styling.
struct SafetyBadgeView: View {
    let level: SafetyLevel
    var body: some View {
        switch level {
        case .safe:   StatusBadge(text: "Safe", tint: Palette.success)
        case .review: StatusBadge(text: "Review", tint: Palette.warning)
        }
    }
}

// MARK: - Buttons

enum AuraButtonStyle { case primary, secondary, destructive, ai }

struct AuraButton: View {
    let title: String
    var icon: String? = nil
    var style: AuraButtonStyle = .primary
    var fullWidth: Bool = false
    let action: () -> Void
    @State private var hover = false
    @State private var pressed = false
    @Environment(\.routeAccent) private var accent

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .bold)) }
                Text(title).font(.auraCallout).fontWeight(.semibold)
            }
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.horizontal, Space.md).padding(.vertical, 9)
            .background(background)
            .foregroundStyle(foreground)
            .overlay(border)
            .clipShape(Capsule())
            .overlay(topHighlight)
            .shadow(color: shadowColor, radius: 12, y: 4)
            .brightness(hover && (style == .primary || style == .ai) ? 0.06 : 0)
            .scaleEffect(pressed ? 0.97 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .simultaneousGesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in pressed = true }.onEnded { _ in pressed = false })
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: pressed)
    }

    @ViewBuilder private var background: some View {
        switch style {
        case .primary: LinearGradient(colors: [accent, accent.opacity(0.76)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .ai:      Gradients.accentPurple
        case .secondary: Palette.glassFill
        case .destructive: hover ? Palette.danger.opacity(0.12) : Color.clear
        }
    }
    private var foreground: Color {
        switch style {
        case .primary, .ai: return Palette.bgBase
        case .secondary: return Palette.textPrimary
        case .destructive: return Palette.danger
        }
    }
    @ViewBuilder private var border: some View {
        switch style {
        case .secondary: Capsule().strokeBorder(hover ? Palette.borderStrong : Palette.hairline, lineWidth: 1)
        case .destructive: Capsule().strokeBorder(Palette.danger.opacity(0.6), lineWidth: 1)
        default: EmptyView()
        }
    }
    @ViewBuilder private var topHighlight: some View {
        if style == .primary || style == .ai {
            Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.18), .clear],
                                                  startPoint: .top, endPoint: .center), lineWidth: 1)
        }
    }
    private var shadowColor: Color {
        switch style {
        case .primary: return accent.opacity(0.38)
        case .ai: return Palette.purple.opacity(0.30)
        default: return .clear
        }
    }
}

// MARK: - Ghost icon button (table quick-actions, top bar)

struct GhostIconButton: View {
    let systemName: String
    var help: String = ""
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(hover ? Palette.textPrimary : Palette.textSecondary)
                .frame(width: 26, height: 26)
                .background(hover ? Palette.glassFill : Color.clear, in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(help)
    }
}

// MARK: - Skeleton loader

struct SkeletonBlock: View {
    var cornerRadius: CGFloat = Radius.chip
    @State private var phase: CGFloat = -1

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Palette.surfaceHi)
            .overlay(
                GeometryReader { geo in
                    LinearGradient(colors: [.clear, .white.opacity(0.06), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: geo.size.width * 0.5)
                        .offset(x: phase * geo.size.width * 1.5)
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
            .onAppear { withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) { phase = 1 } }
    }
}

// MARK: - Thin usage bar

struct UsageBar: View {
    let fraction: Double
    var tint: Color = Palette.teal
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.hairline)
                Capsule().fill(tint)
                    .frame(width: max(0, min(1, fraction)) * geo.size.width)
            }
        }
        .frame(height: height)
    }
}
