import SwiftUI

// MARK: - MacBook Hero Illustration
//
// A silver-aluminium MacBook drawn entirely with SwiftUI shapes & gradients
// (no image assets, no whole-laptop SF Symbol). Front view: a thin-bezel lid
// with a glowing accent-tinted screen, a circular "health ring" progress dial
// on the display, a notch + the section glyph + a live percentage, a brushed-
// aluminium body deck with a hinge shadow and front recess, and a soft floor
// shadow. Compiles on macOS 13 / Swift 6, no external assets.
//
// Drop-in compatible with the old HeroIllustration: `MacBookHeroView(section:)`
// keeps the same ~320x280 footprint and the easeInOut(2.5).repeatForever float,
// so it can replace `HeroIllustration(section: section)` at SectionHeroView
// line 15 with no other changes (Option A).

struct MacBookHeroView: View {
    var accent: Color                 // lid/body tint + screen glow (section.accent)
    var screenIcon: String            // SF Symbol shown small on the screen (section.heroIcon)
    var screenGradient: [Color]       // wallpaper behind the ring (section.gradientColors)
    var progress: Double              // 0...1 fill of the health ring
    var size: CGFloat                 // matches the legacy 320x280 footprint
    var animated: Bool                // drive the idle float + ring sweep

    init(accent: Color,
         screenIcon: String,
         screenGradient: [Color],
         progress: Double = 0.78,
         size: CGFloat = 320,
         animated: Bool = true) {
        self.accent = accent
        self.screenIcon = screenIcon
        self.screenGradient = screenGradient.isEmpty
            ? [Color(red: 0.10, green: 0.10, blue: 0.16),
               Color(red: 0.16, green: 0.16, blue: 0.26),
               Color(red: 0.24, green: 0.24, blue: 0.38)]
            : screenGradient
        self.progress = min(max(progress, 0), 1)
        self.size = size
        self.animated = animated
    }

    @State private var float = false
    @State private var ringSweep: Double = 0

    var body: some View {
        // The whole laptop is laid out against a nominal 320x280 canvas so the
        // surrounding HStack spacing in SectionHeroView stays balanced.
        let scale = size / 320
        let w = size
        let h = 280 * scale

        // Geometry of the device within the canvas.
        let lidWidth   = w * 0.74
        let lidHeight  = h * 0.60
        let baseWidth  = w * 0.92
        let baseHeight = h * 0.060

        VStack(spacing: 0) {
            MacBookLid(accent: accent,
                       screenIcon: screenIcon,
                       screenGradient: screenGradient,
                       shownProgress: animated ? ringSweep : progress)
                .frame(width: lidWidth, height: lidHeight)
                // Tiny hinge gap so the lid visually clears the base.
                .padding(.bottom, h * 0.012)

            MacBookBase(accent: accent)
                .frame(width: baseWidth, height: baseHeight)
        }
        .frame(width: w, height: h)
        // Floor shadow / reflection lives behind the device.
        .background(alignment: .bottom) {
            FloorShadow(accent: accent)
                .frame(width: baseWidth * 0.96, height: h * 0.10)
                .offset(y: h * 0.05)
        }
        .compositingGroup()
        .shadow(color: accent.opacity(0.30), radius: 34, y: 22)
        .shadow(color: .black.opacity(0.40), radius: 18, y: 10)
        .offset(y: float ? -6 : 0)
        .animation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true), value: float)
        .onAppear {
            guard animated else {
                ringSweep = progress
                return
            }
            float = true
            withAnimation(.easeOut(duration: 1.4)) { ringSweep = progress }
        }
        // Keep total footprint identical to the legacy illustration.
        .frame(width: 320 * scale, height: 280 * scale)
    }
}

// MARK: AppSection convenience (clean swap at SectionHeroView line 15)

extension MacBookHeroView {
    init(section: AppSection, progress: Double = 0.78, size: CGFloat = 320, animated: Bool = true) {
        self.init(accent: section.accent,
                  screenIcon: section.heroIcon,
                  screenGradient: section.gradientColors,
                  progress: progress,
                  size: size,
                  animated: animated)
    }
}

// MARK: - Lid (screen)

private struct MacBookLid: View {
    let accent: Color
    let screenIcon: String
    let screenGradient: [Color]
    let shownProgress: Double

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let lidCorner = min(W, H) * 0.085
            let bezel = min(W, H) * 0.05

            ZStack {
                // ── Aluminium lid shell ───────────────────────────────────
                RoundedRectangle(cornerRadius: lidCorner, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.78),
                                     Color(white: 0.62),
                                     Color(white: 0.50)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    // Subtle accent wash so the metal reads as part of the theme.
                    .overlay(
                        RoundedRectangle(cornerRadius: lidCorner, style: .continuous)
                            .fill(accent.opacity(0.10))
                    )
                    // Hairline metallic edge highlight.
                    .overlay(
                        RoundedRectangle(cornerRadius: lidCorner, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.85), .white.opacity(0.05),
                                             .black.opacity(0.18)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.1
                            )
                    )

                // ── Black bezel / glass with glowing display ──────────────
                RoundedRectangle(cornerRadius: lidCorner * 0.78, style: .continuous)
                    .fill(Color(white: 0.04))
                    .padding(bezel)
                    .overlay(
                        ScreenContent(accent: accent,
                                      screenIcon: screenIcon,
                                      screenGradient: screenGradient,
                                      shownProgress: shownProgress,
                                      corner: lidCorner * 0.55)
                            .padding(bezel + 2)
                    )

                // ── Notch ─────────────────────────────────────────────────
                RoundedRectangle(cornerRadius: bezel * 0.4, style: .continuous)
                    .fill(Color(white: 0.04))
                    .frame(width: W * 0.16, height: bezel * 1.05)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, bezel * 0.02)

                // ── Specular glass reflection sweeping the screen ─────────
                ScreenGlare(corner: lidCorner * 0.55)
                    .padding(bezel + 2)
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: Screen content (wallpaper + health ring + glyph)

private struct ScreenContent: View {
    let accent: Color
    let screenIcon: String
    let screenGradient: [Color]
    let shownProgress: Double
    let corner: CGFloat

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let ringSize = s * 0.62
            let lineWidth = ringSize * 0.10

            ZStack {
                // Wallpaper echoes the page background gradient.
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(
                        LinearGradient(colors: screenGradient,
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing)
                    )

                // Accent glow blooming from the centre of the display.
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: [accent.opacity(0.55), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: s * 0.7
                        )
                    )
                    .blendMode(.screen)

                // ── Health ring ───────────────────────────────────────────
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.16), lineWidth: lineWidth)

                    Circle()
                        .trim(from: 0, to: shownProgress)
                        .stroke(
                            AngularGradient(
                                colors: [accent.opacity(0.65), accent,
                                         .white.opacity(0.95), accent],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: accent.opacity(0.8), radius: lineWidth * 0.6)

                    VStack(spacing: ringSize * 0.04) {
                        Image(systemName: screenIcon)
                            .font(.system(size: ringSize * 0.30, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: accent.opacity(0.85), radius: ringSize * 0.06)
                        Text("\(Int((shownProgress * 100).rounded()))%")
                            .font(.system(size: ringSize * 0.135, weight: .bold,
                                          design: .rounded))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                }
                .frame(width: ringSize, height: ringSize)
            }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
    }
}

// MARK: Glass glare overlay

private struct ScreenGlare: View {
    let corner: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [.white.opacity(0.22), .white.opacity(0.03), .clear],
                    startPoint: .topLeading, endPoint: .center
                )
            )
            .blendMode(.plusLighter)
    }
}

// MARK: - Base (keyboard deck + front lip)

private struct MacBookBase: View {
    let accent: Color

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let corner = H * 0.42

            ZStack(alignment: .top) {
                // Aluminium deck.
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.72),
                                     Color(white: 0.55),
                                     Color(white: 0.42)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .fill(accent.opacity(0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.85), .clear],
                                    startPoint: .top, endPoint: .bottom
                                ),
                                lineWidth: 1
                            )
                    )

                // Hinge shadow line where the lid meets the deck.
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.black.opacity(0.35), .clear],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .frame(width: W * 0.62, height: H * 0.32)
                    .clipShape(Capsule())

                // Front-edge recess where you open the lid.
                Capsule()
                    .fill(Color(white: 0.30).opacity(0.55))
                    .frame(width: W * 0.16, height: H * 0.34)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, H * 0.20)
            }
        }
    }
}

// MARK: - Floor shadow / reflection

private struct FloorShadow: View {
    let accent: Color
    var body: some View {
        Ellipse()
            .fill(
                RadialGradient(
                    colors: [accent.opacity(0.45), .black.opacity(0.35), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: 120
                )
            )
            .blur(radius: 14)
            .opacity(0.85)
    }
}

#if DEBUG
struct MacBookHeroView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            LinearGradient(colors: AppSection.smartCare.gradientColors,
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            MacBookHeroView(section: .smartCare)
        }
        .frame(width: 640, height: 480)
    }
}
#endif
